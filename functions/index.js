const crypto = require('crypto');
const { onCall, onRequest, HttpsError } = require('firebase-functions/v2/https');
const { onDocumentUpdated } = require('firebase-functions/v2/firestore');
const { defineSecret } = require('firebase-functions/params');
const admin = require('firebase-admin');

admin.initializeApp();
const db = admin.firestore();

const REGION = 'europe-west1';

const paymobSecretKey = defineSecret('PAYMOB_SECRET_KEY');
const paymobPublicKey = defineSecret('PAYMOB_PUBLIC_KEY');
const paymobCardIntegrationId = defineSecret('PAYMOB_CARD_INTEGRATION_ID');
const paymobWalletIntegrationId = defineSecret('PAYMOB_WALLET_INTEGRATION_ID');
const paymobHmacSecret = defineSecret('PAYMOB_HMAC_SECRET');

const EGYPT_DELIVERY_FEES = {
  cairo: { standard: 35, express: 65 },
  giza: { standard: 40, express: 70 },
  alexandria: { standard: 50, express: 85 },
  qalyubia: { standard: 45, express: 80 },
  'delta & canal': { standard: 60, express: 100 },
};

function buildFunctionUrl(functionName) {
  const projectId = process.env.GCLOUD_PROJECT;
  if (!projectId) return undefined;
  return `https://${REGION}-${projectId}.cloudfunctions.net/${functionName}`;
}

function computeDeliveryFee(governorate, deliveryType) {
  const key = String(governorate || 'cairo').trim().toLowerCase();
  const table = EGYPT_DELIVERY_FEES[key] || { standard: 55, express: 95 };
  return deliveryType === 'express' ? table.express : table.standard;
}

function generateOrderNumber() {
  const random = Math.floor(100000 + Math.random() * 900000);
  return `#EG-${random}`;
}

function assertAdmin(request) {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Please sign in first.');
  }
  if (request.auth.token.admin !== true) {
    throw new HttpsError('permission-denied', 'Merchant admin privileges required.');
  }
}

async function notifyAdminsNewOrder(orderId, orderNumber, totalAmount, paymentMethod) {
  try {
    await admin.messaging().send({
      topic: 'admin_orders',
      notification: {
        title: `New Order ${orderNumber}`,
        body: `EGP ${Number(totalAmount).toFixed(2)} • ${
          paymentMethod === 'cash_on_delivery' ? 'Cash on Delivery' : 'Paid via Paymob'
        }`,
      },
      data: {
        orderId,
        orderNumber,
        type: 'new_order',
      },
    });
  } catch (err) {
    console.warn('Admin FCM topic notification skipped:', err.message);
  }
}

async function computeValidatedTotals(tx, rawItems, shippingAddress, deliveryType, promoCode) {
  if (!Array.isArray(rawItems) || rawItems.length === 0) {
    throw new HttpsError('invalid-argument', 'Cart items cannot be empty.');
  }
  if (!shippingAddress || !shippingAddress.street || !shippingAddress.phone) {
    throw new HttpsError('invalid-argument', 'Valid shipping address is required.');
  }

  let subtotal = 0;
  const orderItems = [];
  const productUpdates = [];

  for (const entry of rawItems) {
    const productId = Number(entry.productId);
    const quantity = Number(entry.quantity);
    if (!Number.isInteger(productId) || !Number.isInteger(quantity) || quantity <= 0) {
      throw new HttpsError('invalid-argument', 'Invalid product quantity.');
    }

    const productRef = db.collection('products').doc(String(productId));
    const productSnap = await tx.get(productRef);
    if (!productSnap.exists) {
      throw new HttpsError('not-found', `Product ${productId} not found.`);
    }

    const product = productSnap.data();
    if (product.isActive === false) {
      throw new HttpsError('failed-precondition', `${product.title} is no longer available.`);
    }

    const currentStock = Number(product.stock ?? 0);
    if (currentStock < quantity) {
      throw new HttpsError(
        'failed-precondition',
        `Insufficient stock for ${product.title}. Available: ${currentStock}.`,
      );
    }

    const unitPrice = Number(product.price);
    subtotal += unitPrice * quantity;
    orderItems.push({
      productId,
      title: product.title,
      image: product.image || '',
      unit: product.unit || '1kg',
      unitPrice,
      quantity,
    });
    productUpdates.push({ ref: productRef, quantity });
  }

  let discountAmount = 0;
  let appliedPromo = null;
  if (promoCode) {
    const code = String(promoCode).trim().toUpperCase();
    const promoSnap = await tx.get(db.collection('promo_codes').doc(code));
    if (!promoSnap.exists) {
      throw new HttpsError('invalid-argument', 'Invalid promo code.');
    }
    const promo = promoSnap.data();
    if (!promo.isActive) {
      throw new HttpsError('failed-precondition', 'Promo code is inactive.');
    }
    if (promo.expiresAt && promo.expiresAt.toDate() < new Date()) {
      throw new HttpsError('failed-precondition', 'Promo code has expired.');
    }
    if (promo.minOrderAmount && subtotal < Number(promo.minOrderAmount)) {
      throw new HttpsError(
        'failed-precondition',
        `Minimum order EGP ${promo.minOrderAmount} required.`,
      );
    }
    const percent = Number(promo.discountPercent || 0);
    const fixed = Number(promo.discountFixed || 0);
    discountAmount = percent > 0 ? (subtotal * percent) / 100 : fixed;
    if (promo.maxDiscount && discountAmount > Number(promo.maxDiscount)) {
      discountAmount = Number(promo.maxDiscount);
    }
    discountAmount = Math.min(discountAmount, subtotal);
    appliedPromo = code;
  }

  const deliveryFee = computeDeliveryFee(shippingAddress.governorate, deliveryType);
  const codFee = 0;
  const totalAmount = Math.max(0, subtotal - discountAmount + deliveryFee + codFee);

  return {
    orderItems,
    productUpdates,
    subtotal,
    deliveryFee,
    codFee,
    discountAmount,
    appliedPromo,
    totalAmount,
  };
}

/**
 * 1) Place Cash on Delivery Order
 */
exports.createCodOrder = onCall({ region: REGION }, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Please sign in first.');
  }

  const { items, shippingAddress, deliveryType = 'standard', promoCode, notes } =
    request.data || {};
  const userId = request.auth.uid;
  const orderRef = db.collection('orders').doc();
  const orderNumber = generateOrderNumber();

  let totalAmount = 0;
  await db.runTransaction(async (tx) => {
    const calc = await computeValidatedTotals(
      tx,
      items,
      shippingAddress,
      deliveryType,
      promoCode,
    );
    totalAmount = calc.totalAmount;

    for (const upd of calc.productUpdates) {
      tx.update(upd.ref, {
        stock: admin.firestore.FieldValue.increment(-upd.quantity),
        sold: admin.firestore.FieldValue.increment(upd.quantity),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }

    const now = admin.firestore.Timestamp.now();
    tx.set(orderRef, {
      id: orderRef.id,
      orderNumber,
      userId,
      items: calc.orderItems,
      subtotal: calc.subtotal,
      deliveryFee: calc.deliveryFee,
      codFee: calc.codFee,
      discountAmount: calc.discountAmount,
      totalAmount: calc.totalAmount,
      currency: 'EGP',
      promoCode: calc.appliedPromo,
      paymentMethod: 'cash_on_delivery',
      paymentStatus: 'pending',
      status: 'confirmed',
      deliveryType,
      shippingAddress,
      estimatedDeliveryText:
        deliveryType === 'express' ? 'Within 60 minutes' : 'Within 2 - 4 hours',
      notes: notes || null,
      statusHistory: [
        {
          status: 'confirmed',
          title: 'Order Placed & Confirmed',
          description: 'Cash on Delivery order confirmed.',
          timestamp: now,
        },
      ],
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
  });

  await notifyAdminsNewOrder(orderRef.id, orderNumber, totalAmount, 'cash_on_delivery');
  return { orderId: orderRef.id, orderNumber };
});

/**
 * 2) Initiate Paymob Egypt Unified Checkout Intention
 */
exports.createPaymobIntention = onCall(
  {
    region: REGION,
    secrets: [
      paymobSecretKey,
      paymobPublicKey,
      paymobCardIntegrationId,
      paymobWalletIntegrationId,
    ],
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Please sign in first.');
    }

    const {
      items,
      shippingAddress,
      deliveryType = 'standard',
      paymentMethod = 'paymob_card',
      promoCode,
      notes,
    } = request.data || {};
    const userId = request.auth.uid;
    const orderRef = db.collection('orders').doc();
    const orderNumber = generateOrderNumber();

    let calc;
    await db.runTransaction(async (tx) => {
      calc = await computeValidatedTotals(
        tx,
        items,
        shippingAddress,
        deliveryType,
        promoCode,
      );

      const now = admin.firestore.Timestamp.now();
      tx.set(orderRef, {
        id: orderRef.id,
        orderNumber,
        userId,
        items: calc.orderItems,
        subtotal: calc.subtotal,
        deliveryFee: calc.deliveryFee,
        codFee: 0,
        discountAmount: calc.discountAmount,
        totalAmount: calc.totalAmount,
        currency: 'EGP',
        promoCode: calc.appliedPromo,
        paymentMethod,
        paymentStatus: 'pending',
        status: 'pending',
        deliveryType,
        shippingAddress,
        estimatedDeliveryText:
          deliveryType === 'express' ? 'Within 60 minutes' : 'Within 2 - 4 hours',
        notes: notes || null,
        statusHistory: [
          {
            status: 'pending',
            title: 'Awaiting Paymob Payment',
            description: 'Waiting for payment confirmation.',
            timestamp: now,
          },
        ],
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });

    const integrationId =
      paymentMethod === 'paymob_wallet'
        ? Number(paymobWalletIntegrationId.value())
        : Number(paymobCardIntegrationId.value());

    const fullName = String(shippingAddress.recipientName || 'Customer Name').trim();
    const nameParts = fullName.split(/\s+/);
    const firstName = nameParts[0] || 'Customer';
    const lastName = nameParts.slice(1).join(' ') || 'Egypt';

    const notificationUrl = buildFunctionUrl('paymobWebhook');
    const redirectionUrl = buildFunctionUrl('paymobRedirect');

    const intentionBody = {
      amount: Math.round(calc.totalAmount * 100),
      currency: 'EGP',
      payment_methods: [integrationId],
      items: calc.orderItems.map((i) => ({
        name: i.title,
        amount: Math.round(i.unitPrice * 100),
        description: i.unit,
        quantity: i.quantity,
      })),
      billing_data: {
        apartment: shippingAddress.apartment || 'NA',
        first_name: firstName,
        last_name: lastName,
        street: shippingAddress.street || 'NA',
        building: shippingAddress.building || 'NA',
        phone_number: shippingAddress.phone,
        city: shippingAddress.area || 'Cairo',
        country: 'EG',
        email: request.auth.token.email || 'customer@nectar-egypt.com',
        floor: shippingAddress.floor || 'NA',
        state: shippingAddress.governorate || 'Cairo',
      },
      special_reference: orderRef.id,
      ...(notificationUrl ? { notification_url: notificationUrl } : {}),
      ...(redirectionUrl ? { redirection_url: redirectionUrl } : {}),
    };

    const resp = await fetch('https://accept.paymob.com/v1/intention/', {
      method: 'POST',
      headers: {
        Authorization: `Token ${paymobSecretKey.value()}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(intentionBody),
    });

    const data = await resp.json();
    if (!resp.ok || !data.client_secret) {
      await orderRef.update({
        paymentStatus: 'failed',
        status: 'cancelled',
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      throw new HttpsError(
        'internal',
        data.detail || 'Could not initialize Paymob payment session.',
      );
    }

    const checkoutUrl = `https://accept.paymob.com/unifiedcheckout/?publicKey=${encodeURIComponent(
      paymobPublicKey.value(),
    )}&clientSecret=${encodeURIComponent(data.client_secret)}`;

    await orderRef.update({
      paymobOrderId: data.intention_order_id ? String(data.intention_order_id) : null,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    return {
      orderId: orderRef.id,
      orderNumber,
      checkoutUrl,
    };
  },
);

/**
 * 2b) Lightweight Redirect Landing Page for Paymob WebView
 */
exports.paymobRedirect = onRequest({ region: REGION }, (req, res) => {
  const isSuccess = String(req.query.success || '').toLowerCase() === 'true';
  res.status(200).send(`<!doctype html>
<html>
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"></head>
<body style="font-family:sans-serif;text-align:center;padding:48px 20px;">
  <h2>${isSuccess ? 'Payment Received' : 'Payment Not Completed'}</h2>
  <p>${isSuccess ? 'Returning to Nectar Egypt...' : 'Returning to checkout...'}</p>
</body>
</html>`);
});

/**
 * 3) Paymob Processed Callback / Webhook with HMAC-SHA512 Verification
 */
exports.paymobWebhook = onRequest(
  { region: REGION, secrets: [paymobHmacSecret] },
  async (req, res) => {
    try {
      const payload = req.body && req.body.obj ? req.body.obj : req.body;
      const receivedHmac = req.query.hmac || req.headers['hmac'];

      if (!payload || !receivedHmac) {
        return res.status(400).send('Missing payload or HMAC');
      }

      const fields = [
        payload.amount_cents,
        payload.created_at,
        payload.currency,
        payload.error_occured,
        payload.has_parent_transaction,
        payload.id,
        payload.integration_id,
        payload.is_3d_secure,
        payload.is_auth,
        payload.is_capture,
        payload.is_refunded,
        payload.is_standalone_payment,
        payload.is_voided,
        payload.order && payload.order.id,
        payload.owner,
        payload.pending,
        payload.source_data && payload.source_data.pan,
        payload.source_data && payload.source_data.sub_type,
        payload.source_data && payload.source_data.type,
        payload.success,
      ];

      const concatenated = fields
        .map((v) => (v === undefined || v === null ? '' : String(v)))
        .join('');

      const expectedHmac = crypto
        .createHmac('sha512', paymobHmacSecret.value())
        .update(concatenated)
        .digest('hex');

      if (expectedHmac !== String(receivedHmac).toLowerCase()) {
        return res.status(403).send('Invalid HMAC signature');
      }

      const orderId =
        (payload.order && payload.order.merchant_order_id) ||
        payload.special_reference;
      if (!orderId) {
        return res.status(400).send('Missing merchant order reference');
      }

      const orderRef = db.collection('orders').doc(String(orderId));
      const isSuccess = payload.success === true || payload.success === 'true';

      let confirmedOrder = null;
      await db.runTransaction(async (tx) => {
        const snap = await tx.get(orderRef);
        if (!snap.exists) return;
        const order = snap.data();

        if (order.paymentStatus === 'paid') return;

        if (isSuccess) {
          for (const item of order.items || []) {
            const pRef = db.collection('products').doc(String(item.productId));
            tx.update(pRef, {
              stock: admin.firestore.FieldValue.increment(-Number(item.quantity)),
              sold: admin.firestore.FieldValue.increment(Number(item.quantity)),
              updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            });
          }

          tx.update(orderRef, {
            paymentStatus: 'paid',
            status: 'confirmed',
            paymobTransactionId: String(payload.id || ''),
            statusHistory: admin.firestore.FieldValue.arrayUnion({
              status: 'confirmed',
              title: 'Order Confirmed (Paymob Paid)',
              description: 'Online payment verified by Paymob.',
              timestamp: admin.firestore.Timestamp.now(),
            }),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          });
          confirmedOrder = order;
        } else {
          tx.update(orderRef, {
            paymentStatus: 'failed',
            status: 'cancelled',
            paymobTransactionId: String(payload.id || ''),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          });
        }
      });

      if (confirmedOrder) {
        await notifyAdminsNewOrder(
          String(orderId),
          confirmedOrder.orderNumber,
          confirmedOrder.totalAmount,
          confirmedOrder.paymentMethod,
        );
      }

      return res.status(200).send('OK');
    } catch (err) {
      console.error('Paymob webhook error:', err);
      return res.status(500).send('Webhook Error');
    }
  },
);

/**
 * 4) Cancel Order (restores stock if confirmed)
 */
exports.cancelOrder = onCall({ region: REGION }, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Please sign in first.');
  }
  const { orderId } = request.data || {};
  if (!orderId) {
    throw new HttpsError('invalid-argument', 'orderId is required.');
  }

  const orderRef = db.collection('orders').doc(String(orderId));
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(orderRef);
    if (!snap.exists) {
      throw new HttpsError('not-found', 'Order not found.');
    }
    const order = snap.data();
    if (order.userId !== request.auth.uid && request.auth.token.admin !== true) {
      throw new HttpsError('permission-denied', 'Not your order.');
    }
    if (order.status !== 'pending' && order.status !== 'confirmed') {
      throw new HttpsError(
        'failed-precondition',
        'Order can no longer be cancelled once preparing starts.',
      );
    }

    if (order.status === 'confirmed') {
      for (const item of order.items || []) {
        const pRef = db.collection('products').doc(String(item.productId));
        tx.update(pRef, {
          stock: admin.firestore.FieldValue.increment(Number(item.quantity)),
          sold: admin.firestore.FieldValue.increment(-Number(item.quantity)),
        });
      }
    }

    tx.update(orderRef, {
      status: 'cancelled',
      statusHistory: admin.firestore.FieldValue.arrayUnion({
        status: 'cancelled',
        title: 'Order Cancelled',
        description:
          request.auth.token.admin === true
            ? 'Cancelled by merchant admin.'
            : 'Cancelled by customer.',
        timestamp: admin.firestore.Timestamp.now(),
      }),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
  });

  return { cancelled: true };
});

/**
 * 5) Customer Product Review Submission & Rating Aggregation
 */
exports.submitProductReview = onCall({ region: REGION }, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Please sign in to post a review.');
  }
  const { productId, rating, comment } = request.data || {};
  const numericProductId = Number(productId);
  const numericRating = Number(rating);

  if (!Number.isInteger(numericProductId) || numericRating < 1 || numericRating > 5) {
    throw new HttpsError('invalid-argument', 'Valid productId and rating (1-5) required.');
  }

  const userId = request.auth.uid;
  const userSnap = await db.collection('users').doc(userId).get();
  const userName =
    (userSnap.exists && userSnap.data().name) ||
    request.auth.token.name ||
    'Verified Shopper';

  const productRef = db.collection('products').doc(String(numericProductId));
  const reviewRef = productRef.collection('reviews').doc(userId);

  await reviewRef.set({
    userId,
    userName,
    rating: numericRating,
    comment: String(comment || '').trim(),
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  const allReviewsSnap = await productRef.collection('reviews').get();
  let sum = 0;
  allReviewsSnap.forEach((doc) => {
    sum += Number(doc.data().rating || 0);
  });
  const count = allReviewsSnap.size;
  const avg = count > 0 ? Number((sum / count).toFixed(1)) : 5.0;

  await productRef.set(
    {
      rating: avg,
      reviewCount: count,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    },
    { merge: true },
  );

  return { rating: avg, reviewCount: count };
});

/**
 * 6) Merchant Admin: Update Order Status & Assign Delivery Partner
 */
exports.adminUpdateOrderStatus = onCall({ region: REGION }, async (request) => {
  assertAdmin(request);

  const {
    orderId,
    status,
    driverName,
    driverPhone,
    driverVehicle,
    estimatedDeliveryText,
  } = request.data || {};

  const allowed = ['confirmed', 'preparing', 'out_for_delivery', 'delivered', 'cancelled'];
  if (!orderId || !allowed.includes(status)) {
    throw new HttpsError('invalid-argument', 'Valid orderId and status are required.');
  }

  const titles = {
    confirmed: 'Order Confirmed',
    preparing: 'Packed & Ready',
    out_for_delivery: 'Out for Delivery',
    delivered: 'Delivered',
    cancelled: 'Order Cancelled',
  };
  const descriptions = {
    confirmed: 'Merchant confirmed your order.',
    preparing: 'Items packed and checked for quality.',
    out_for_delivery: 'Courier is on the way to your location.',
    delivered: 'Order handed over to customer.',
    cancelled: 'Cancelled by merchant.',
  };

  const orderRef = db.collection('orders').doc(String(orderId));
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(orderRef);
    if (!snap.exists) {
      throw new HttpsError('not-found', 'Order not found.');
    }
    const current = snap.data();

    if (
      status === 'cancelled' &&
      current.status !== 'cancelled' &&
      (current.status === 'confirmed' || current.status === 'preparing')
    ) {
      for (const item of current.items || []) {
        const pRef = db.collection('products').doc(String(item.productId));
        tx.update(pRef, {
          stock: admin.firestore.FieldValue.increment(Number(item.quantity)),
          sold: admin.firestore.FieldValue.increment(-Number(item.quantity)),
        });
      }
    }

    const updates = {
      status,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      ...(driverName !== undefined ? { driverName: driverName || null } : {}),
      ...(driverPhone !== undefined ? { driverPhone: driverPhone || null } : {}),
      ...(driverVehicle !== undefined ? { driverVehicle: driverVehicle || null } : {}),
      ...(estimatedDeliveryText !== undefined && estimatedDeliveryText
        ? { estimatedDeliveryText }
        : {}),
      ...(status === 'delivered' && current.paymentMethod === 'cash_on_delivery'
        ? { paymentStatus: 'paid' }
        : {}),
    };

    if (current.status !== status) {
      updates.statusHistory = admin.firestore.FieldValue.arrayUnion({
        status,
        title: titles[status],
        description: descriptions[status],
        timestamp: admin.firestore.Timestamp.now(),
      });
    }

    tx.update(orderRef, updates);
  });

  return { updated: true };
});

/**
 * 7) Merchant Admin: Upsert Product & Stock
 */
exports.adminUpsertProduct = onCall({ region: REGION }, async (request) => {
  assertAdmin(request);
  const p = request.data || {};
  const id = Number(p.id);
  if (!Number.isInteger(id) || id <= 0 || !p.title || Number(p.price) <= 0) {
    throw new HttpsError('invalid-argument', 'Valid product id, title, and price required.');
  }

  const docRef = db.collection('products').doc(String(id));
  await docRef.set(
    {
      id,
      title: String(p.title).trim(),
      description: String(p.description || '').trim(),
      category: String(p.category || 'pantry').trim().toLowerCase(),
      price: Number(p.price),
      ...(p.originalPrice ? { originalPrice: Number(p.originalPrice) } : { originalPrice: null }),
      unit: String(p.unit || '1kg').trim(),
      stock: Math.max(0, Number(p.stock ?? 0)),
      image: String(p.image || '').trim(),
      nutrition: String(p.nutrition || 'Energy: 120 kcal | Protein: 2g | Carbs: 18g'),
      isActive: p.isActive !== false,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    },
    { merge: true },
  );

  return { id };
});

/**
 * 8) Merchant Admin: Upsert Promo Code
 */
exports.adminUpsertPromoCode = onCall({ region: REGION }, async (request) => {
  assertAdmin(request);
  const { code, discountPercent = 0, discountFixed = 0, minOrderAmount = 0, maxDiscount, isActive = true } =
    request.data || {};

  const normalized = String(code || '').trim().toUpperCase();
  if (!normalized) {
    throw new HttpsError('invalid-argument', 'Promo code is required.');
  }

  await db.collection('promo_codes').doc(normalized).set(
    {
      code: normalized,
      discountPercent: Number(discountPercent),
      discountFixed: Number(discountFixed),
      minOrderAmount: Number(minOrderAmount),
      ...(maxDiscount ? { maxDiscount: Number(maxDiscount) } : { maxDiscount: null }),
      isActive: Boolean(isActive),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    },
    { merge: true },
  );

  return { code: normalized };
});

/**
 * 9) Push Notification whenever Order Status changes
 */
exports.onOrderStatusUpdated = onDocumentUpdated(
  { document: 'orders/{orderId}', region: REGION },
  async (event) => {
    const before = event.data.before.data();
    const after = event.data.after.data();
    if (!before || !after || before.status === after.status) return;

    const userSnap = await db.collection('users').doc(after.userId).get();
    const fcmToken = userSnap.exists ? userSnap.data().fcmToken : null;
    if (!fcmToken) return;

    const statusTitles = {
      confirmed: 'Order Confirmed',
      preparing: 'Order is Being Packed',
      out_for_delivery: 'Driver is on the way!',
      delivered: 'Order Delivered',
      cancelled: 'Order Cancelled',
    };

    await admin.messaging().send({
      token: fcmToken,
      notification: {
        title: `${statusTitles[after.status] || 'Order Update'} (${after.orderNumber})`,
        body: `Your order status is now: ${after.status.replaceAll('_', ' ')}.`,
      },
      data: {
        orderId: event.params.orderId,
        status: after.status,
      },
    });
  },
);
