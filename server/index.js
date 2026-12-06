require('dotenv').config();
const crypto = require('crypto');
const express = require('express');
const cors = require('cors');
const admin = require('firebase-admin');
const { badRequest, normalizeItems, validateOrderTransition, validateShipping, verifyPaymentOrder } = require('./order_logic');

if (!admin.apps.length) {
  const serviceAccountRaw = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
  if (serviceAccountRaw) {
    const serviceAccount = JSON.parse(serviceAccountRaw);
    admin.initializeApp({
      credential: admin.credential.cert(serviceAccount),
    });
  } else {
    admin.initializeApp();
  }
}

const db = admin.firestore();
const app = express();
app.use(cors());
app.use(express.json());

const EGYPT_DELIVERY_FEES = {
  cairo: { standard: 35, express: 65 },
  giza: { standard: 40, express: 70 },
  alexandria: { standard: 50, express: 85 },
  qalyubia: { standard: 45, express: 80 },
  'delta & canal': { standard: 60, express: 100 },
};

function computeDeliveryFee(governorate, deliveryType) {
  const key = String(governorate || 'cairo').trim().toLowerCase();
  const table = EGYPT_DELIVERY_FEES[key] || { standard: 55, express: 95 };
  return deliveryType === 'express' ? table.express : table.standard;
}

function generateOrderNumber() {
  const random = Math.floor(100000 + Math.random() * 900000);
  return `#EG-${random}`;
}

function getBaseUrl(req) {
  if (process.env.PUBLIC_BASE_URL) {
    return process.env.PUBLIC_BASE_URL.replace(/\/+$/, '');
  }
  const proto = req.headers['x-forwarded-proto'] || req.protocol || 'https';
  const host = req.headers['x-forwarded-host'] || req.get('host');
  return `${proto}://${host}`;
}

async function requireAuth(req, res, next) {
  try {
    const authHeader = req.headers.authorization || '';
    const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7) : '';
    if (!token) {
      return res.status(401).json({ error: 'Authentication token required.' });
    }
    req.user = await admin.auth().verifyIdToken(token);
    return next();
  } catch (err) {
    return res.status(401).json({ error: 'Invalid or expired Firebase token.' });
  }
}

function requireAdmin(req, res, next) {
  if (!req.user || req.user.admin !== true) {
    return res.status(403).json({ error: 'Merchant admin privileges required.' });
  }
  return next();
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
      data: { orderId, orderNumber, type: 'new_order' },
    });
  } catch (err) {
    console.warn('Admin FCM skipped:', err.message);
  }
}

async function notifyCustomerStatus(userId, orderId, orderNumber, status) {
  try {
    const userSnap = await db.collection('users').doc(userId).get();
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
        title: `${statusTitles[status] || 'Order Update'} (${orderNumber})`,
        body: `Your order status is now: ${status.replaceAll('_', ' ')}.`,
      },
      data: { orderId, status },
    });
  } catch (err) {
    console.warn('Customer FCM skipped:', err.message);
  }
}

async function computeValidatedTotals(tx, rawItems, shippingAddress, deliveryType, promoCode) {
  const items = normalizeItems(rawItems);
  validateShipping(shippingAddress, deliveryType);
  if (promoCode != null && (typeof promoCode !== 'string' || !/^[A-Za-z0-9_-]{2,30}$/.test(promoCode))) {
    throw badRequest('Invalid promo code.');
  }

  let subtotal = 0;
  const orderItems = [];
  const productUpdates = [];

  for (const entry of items) {
    const productId = Number(entry.productId);
    const quantity = Number(entry.quantity);
    if (!Number.isInteger(productId) || !Number.isInteger(quantity) || quantity <= 0) {
      throw Object.assign(new Error('Invalid product quantity.'), { statusCode: 400 });
    }

    const productRef = db.collection('products').doc(String(productId));
    const productSnap = await tx.get(productRef);
    if (!productSnap.exists) {
      throw Object.assign(new Error(`Product ${productId} not found.`), { statusCode: 404 });
    }

    const product = productSnap.data();
    if (product.isActive === false || product.isDeleted === true) {
      throw Object.assign(new Error(`${product.title} is no longer available.`), {
        statusCode: 409,
      });
    }

    const currentStock = Number(product.stock ?? 0);
    if (currentStock < quantity) {
      throw Object.assign(
        new Error(`Insufficient stock for ${product.title}. Available: ${currentStock}.`),
        { statusCode: 409 },
      );
    }

    const unitPrice = Number(product.price);
    if (!Number.isFinite(unitPrice) || unitPrice <= 0 || !Number.isSafeInteger(currentStock) || currentStock < 0) {
      throw badRequest('Invalid catalog price or stock. Contact the store.', 409);
    }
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
      throw Object.assign(new Error('Invalid promo code.'), { statusCode: 400 });
    }
    const promo = promoSnap.data();
    if (!promo.isActive) {
      throw Object.assign(new Error('Promo code is inactive.'), { statusCode: 400 });
    }
    if (promo.expiresAt && promo.expiresAt.toDate() < new Date()) {
      throw Object.assign(new Error('Promo code has expired.'), { statusCode: 400 });
    }
    if (promo.minOrderAmount && subtotal < Number(promo.minOrderAmount)) {
      throw Object.assign(
        new Error(`Minimum order EGP ${promo.minOrderAmount} required.`),
        { statusCode: 400 },
      );
    }
    const percent = Number(promo.discountPercent || 0);
    const fixed = Number(promo.discountFixed || 0);
    discountAmount = percent > 0 ? (subtotal * percent) / 100 : fixed;
    if (promo.maxDiscount != null && discountAmount > Number(promo.maxDiscount)) {
      discountAmount = Number(promo.maxDiscount);
    }
    if (!Number.isFinite(discountAmount) || discountAmount < 0 || percent < 0 || percent > 100) {
      throw badRequest('Invalid promotion configuration.');
    }
    discountAmount = Math.min(discountAmount, subtotal);
    appliedPromo = code;
  }

  const deliveryFee = computeDeliveryFee(shippingAddress.governorate, deliveryType);
  const totalAmount = Math.round(Math.max(0, subtotal - discountAmount + deliveryFee) * 100) / 100;

  return {
    orderItems,
    productUpdates,
    subtotal,
    deliveryFee,
    codFee: 0,
    discountAmount,
    appliedPromo,
    totalAmount,
  };
}

app.get(['/', '/health'], (req, res) => {
  res.json({ ok: true, service: 'nectar-egypt-server' });
});

app.post('/api/orders/cod', requireAuth, async (req, res) => {
  try {
    const { items, shippingAddress, deliveryType = 'standard', promoCode, notes } = req.body || {};
    if (notes != null && (typeof notes !== 'string' || notes.length > 2000)) throw badRequest('Invalid order notes.');
    const userId = req.user.uid;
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
    return res.json({ orderId: orderRef.id, orderNumber });
  } catch (err) {
    return res.status(err.statusCode || 500).json({ error: err.message });
  }
});

app.post('/api/payments/paymob/intention', requireAuth, async (req, res) => {
  try {
    if (process.env.ENABLE_PAYMOB !== 'true') {
      return res.status(503).json({ error: 'Online payment is not enabled by the store yet.' });
    }
    const secretKey = process.env.PAYMOB_SECRET_KEY;
    const publicKey = process.env.PAYMOB_PUBLIC_KEY;
    const cardIntegrationId = process.env.PAYMOB_CARD_INTEGRATION_ID;
    const walletIntegrationId = process.env.PAYMOB_WALLET_INTEGRATION_ID;

    if (!secretKey || !publicKey || !cardIntegrationId) {
      return res.status(500).json({
        error: 'Paymob environment variables are not configured on the server yet.',
      });
    }

    const {
      items,
      shippingAddress,
      deliveryType = 'standard',
      paymentMethod = 'paymob_card',
      promoCode,
      notes,
    } = req.body || {};

    if (!['paymob_card', 'paymob_wallet'].includes(paymentMethod)) throw badRequest('Invalid payment method.');
    if (notes != null && (typeof notes !== 'string' || notes.length > 2000)) throw badRequest('Invalid order notes.');
    const userId = req.user.uid;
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
      paymentMethod === 'paymob_wallet' && walletIntegrationId
        ? Number(walletIntegrationId)
        : Number(cardIntegrationId);

    const fullName = String(shippingAddress.recipientName || 'Customer Name').trim();
    const parts = fullName.split(/\s+/);
    const baseUrl = getBaseUrl(req);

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
        first_name: parts[0] || 'Customer',
        last_name: parts.slice(1).join(' ') || 'Egypt',
        street: shippingAddress.street || 'NA',
        building: shippingAddress.building || 'NA',
        phone_number: shippingAddress.phone,
        city: shippingAddress.area || 'Cairo',
        country: 'EG',
        email: req.user.email || 'customer@nectar-egypt.com',
        floor: shippingAddress.floor || 'NA',
        state: shippingAddress.governorate || 'Cairo',
      },
      special_reference: orderRef.id,
      notification_url: `${baseUrl}/api/webhooks/paymob`,
      redirection_url: `${baseUrl}/api/payments/paymob/redirect`,
    };

    const resp = await fetch('https://accept.paymob.com/v1/intention/', {
      method: 'POST',
      headers: {
        Authorization: `Token ${secretKey}`,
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
      return res.status(502).json({
        error: data.detail || 'Could not initialize Paymob payment session.',
      });
    }

    const checkoutUrl = `https://accept.paymob.com/unifiedcheckout/?publicKey=${encodeURIComponent(
      publicKey,
    )}&clientSecret=${encodeURIComponent(data.client_secret)}`;

    await orderRef.update({
      paymobOrderId: data.intention_order_id ? String(data.intention_order_id) : null,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    return res.json({ orderId: orderRef.id, orderNumber, checkoutUrl });
  } catch (err) {
    return res.status(err.statusCode || 500).json({ error: err.message });
  }
});

app.get('/api/payments/paymob/redirect', (req, res) => {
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

app.post('/api/webhooks/paymob', async (req, res) => {
  try {
    const hmacSecret = process.env.PAYMOB_HMAC_SECRET;
    const payload = req.body && req.body.obj ? req.body.obj : req.body;
    const receivedHmac = req.query.hmac || req.headers['hmac'];

    if (!hmacSecret || !payload || !receivedHmac) {
      return res.status(400).send('Missing HMAC configuration or payload');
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
      .createHmac('sha512', hmacSecret)
      .update(concatenated)
      .digest('hex');

    if (!/^[a-f0-9]{128}$/i.test(String(receivedHmac)) || !crypto.timingSafeEqual(Buffer.from(expectedHmac, 'hex'), Buffer.from(String(receivedHmac), 'hex'))) {
      return res.status(403).send('Invalid HMAC signature');
    }

    const orderId =
      (payload.order && payload.order.merchant_order_id) || payload.special_reference;
    if (!orderId) {
      return res.status(400).send('Missing order reference');
    }

    const orderRef = db.collection('orders').doc(String(orderId));
    const isSuccess = payload.success === true || payload.success === 'true';

    let confirmedOrder = null;
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(orderRef);
      if (!snap.exists) return;
      const order = snap.data();
      verifyPaymentOrder(order, payload, [process.env.PAYMOB_CARD_INTEGRATION_ID, process.env.PAYMOB_WALLET_INTEGRATION_ID].filter(Boolean));
      if (order.paymentStatus === 'paid') return;
      if (payload.pending === true || payload.pending === 'true' ||
          payload.is_refunded === true || payload.is_refunded === 'true' ||
          payload.is_voided === true || payload.is_voided === 'true' ||
          payload.is_auth === true || payload.is_auth === 'true') return;

      if (isSuccess) {
        const stockSnapshots = [];
        for (const item of order.items || []) {
          stockSnapshots.push(await tx.get(db.collection('products').doc(String(item.productId))));
        }
        const canFulfil = order.status === 'pending' && stockSnapshots.every((p, i) =>
          p.exists && p.data().isActive !== false && p.data().isDeleted !== true && Number(p.data().stock) >= order.items[i].quantity);
        if (!canFulfil) {
          // Payment must remain recorded even if stock sold out or a cancellation raced the callback.
          tx.update(orderRef, { paymentStatus: 'paid', status: 'cancelled', needsRefund: true,
            paymobTransactionId: String(payload.id || ''),
            notes: 'Payment received but order cannot be fulfilled. Merchant refund required.',
            updatedAt: admin.firestore.FieldValue.serverTimestamp() });
          return;
        }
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
      await notifyCustomerStatus(
        confirmedOrder.userId,
        String(orderId),
        confirmedOrder.orderNumber,
        'confirmed',
      );
    }

    return res.status(200).send('OK');
  } catch (err) {
    console.error('Paymob webhook error:', err);
    return res.status(500).send('Webhook error');
  }
});

app.post('/api/orders/cancel', requireAuth, async (req, res) => {
  try {
    const { orderId } = req.body || {};
    if (!orderId) return res.status(400).json({ error: 'orderId is required.' });

    const orderRef = db.collection('orders').doc(String(orderId));
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(orderRef);
      if (!snap.exists) {
        throw Object.assign(new Error('Order not found.'), { statusCode: 404 });
      }
      const order = snap.data();
      if (order.userId !== req.user.uid && req.user.admin !== true) {
        throw Object.assign(new Error('Permission denied.'), { statusCode: 403 });
      }
      if (order.status === 'cancelled') return;
      validateOrderTransition(order, 'cancelled');
      if (order.status !== 'pending' && order.status !== 'confirmed') {
        throw Object.assign(
          new Error('Order can no longer be cancelled once preparing starts.'),
          { statusCode: 409 },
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
          description: 'Cancelled by customer.',
          timestamp: admin.firestore.Timestamp.now(),
        }),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });

    return res.json({ cancelled: true });
  } catch (err) {
    return res.status(err.statusCode || 500).json({ error: err.message });
  }
});

app.post('/api/admin/orders/status', requireAuth, requireAdmin, async (req, res) => {
  try {
    const { orderId, status, driverName, driverPhone, driverVehicle, estimatedDeliveryText } =
      req.body || {};
    for (const value of [driverName, driverPhone, driverVehicle, estimatedDeliveryText]) {
      if (value != null && (typeof value !== 'string' || value.length > 300)) throw badRequest('Invalid driver or delivery details.');
    }
    if (typeof orderId !== 'string' || !orderId || orderId.includes('/')) throw badRequest('Valid order ID required.');
    const orderRef = db.collection('orders').doc(String(orderId));
    let updatedOrder = null;

    await db.runTransaction(async (tx) => {
      const snap = await tx.get(orderRef);
      if (!snap.exists) {
        throw Object.assign(new Error('Order not found.'), { statusCode: 404 });
      }
      const current = snap.data();
      validateOrderTransition(current, status);
      if (current.status === status && !driverName && !driverPhone && !driverVehicle && !estimatedDeliveryText) return;
      if (status === 'cancelled' && current.status !== 'cancelled' && current.status !== 'pending') {
        for (const item of current.items || []) {
          tx.update(db.collection('products').doc(String(item.productId)), {
            stock: admin.firestore.FieldValue.increment(Number(item.quantity)),
            sold: admin.firestore.FieldValue.increment(-Number(item.quantity)),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          });
        }
      }
      updatedOrder = current;
      tx.update(orderRef, {
        status,
        ...(driverName !== undefined ? { driverName: driverName || null } : {}),
        ...(driverPhone !== undefined ? { driverPhone: driverPhone || null } : {}),
        ...(driverVehicle !== undefined ? { driverVehicle: driverVehicle || null } : {}),
        ...(estimatedDeliveryText ? { estimatedDeliveryText } : {}),
        ...(status === 'delivered' && current.paymentMethod === 'cash_on_delivery'
          ? { paymentStatus: 'paid' }
          : {}),
        statusHistory: admin.firestore.FieldValue.arrayUnion({
          status,
          title: status.replaceAll('_', ' '),
          description: `Updated to ${status.replaceAll('_', ' ')}.`,
          timestamp: admin.firestore.Timestamp.now(),
        }),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });

    if (updatedOrder) {
      await notifyCustomerStatus(
        updatedOrder.userId,
        String(orderId),
        updatedOrder.orderNumber,
        status,
      );
    }
    return res.json({ updated: true });
  } catch (err) {
    return res.status(err.statusCode || 500).json({ error: err.message });
  }
});

app.post('/api/products/review', requireAuth, async (req, res) => {
  try {
    const { productId, rating, comment = '' } = req.body || {};
    if (!Number.isSafeInteger(productId) || productId <= 0 || !Number.isInteger(rating) || rating < 1 || rating > 5 ||
        typeof comment !== 'string' || comment.length > 2000) throw badRequest('Invalid review.');
    const productRef = db.collection('products').doc(String(productId));
    const reviewRef = productRef.collection('reviews').doc(req.user.uid);
    const user = await admin.auth().getUser(req.user.uid);
    await db.runTransaction(async (tx) => {
      const product = await tx.get(productRef);
      const previous = await tx.get(reviewRef);
      if (!product.exists || product.data().isDeleted === true) throw badRequest('Product unavailable.', 404);
      const current = product.data();
      const oldCount = Number(current.reviewCount || 0);
      const oldSum = Number(current.ratingSum ?? Number(current.rating || 0) * oldCount);
      const count = oldCount + (previous.exists ? 0 : 1);
      const sum = oldSum - (previous.exists ? Number(previous.data().rating) : 0) + rating;
      tx.set(reviewRef, {userId: req.user.uid, userName: user.displayName || 'Shopper', rating,
        comment: comment.trim(), createdAt: admin.firestore.FieldValue.serverTimestamp()});
      tx.update(productRef, {reviewCount: count, ratingSum: sum,
        rating: Math.round(sum / Math.max(count, 1) * 10) / 10,
        updatedAt: admin.firestore.FieldValue.serverTimestamp()});
    });
    return res.json({saved: true});
  } catch (err) { return res.status(err.statusCode || 500).json({error: err.message}); }
});

const PORT = process.env.PORT || 8080;
if (require.main === module) {
  app.listen(PORT, () => {
    console.log(`Nectar Egypt API server listening on port ${PORT}`);
  });
}

module.exports = app;
