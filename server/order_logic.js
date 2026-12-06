'use strict';

function badRequest(message, statusCode = 400) {
  return Object.assign(new Error(message), { statusCode });
}

function normalizeItems(items) {
  if (!Array.isArray(items) || !items.length || items.length > 100) {
    throw badRequest('Provide between 1 and 100 cart lines.');
  }
  const merged = new Map();
  for (const entry of items) {
    if (!entry || !Number.isSafeInteger(entry.productId) || entry.productId <= 0 ||
        !Number.isSafeInteger(entry.quantity) || entry.quantity <= 0 || entry.quantity > 10000) {
      throw badRequest('Invalid product or quantity.');
    }
    const quantity = (merged.get(entry.productId) || 0) + entry.quantity;
    if (quantity > 10000) throw badRequest('Quantity exceeds the allowed limit.');
    merged.set(entry.productId, quantity);
  }
  return [...merged].map(([productId, quantity]) => ({ productId, quantity }));
}

function validateOrderTransition(order, next) {
  const allowed = {
    pending: ['cancelled'],
    confirmed: ['preparing', 'cancelled'],
    preparing: ['out_for_delivery', 'cancelled'],
    out_for_delivery: ['delivered', 'cancelled'],
    delivered: [], cancelled: [],
  };
  if (!Object.hasOwn(allowed, next)) throw badRequest('Invalid order status.');
  if (!Object.hasOwn(allowed, order.status)) throw badRequest('Unknown current status.', 409);
  if (order.status === next) return;
  if (!allowed[order.status].includes(next)) throw badRequest('This order status transition is not allowed.', 409);
  if (next === 'cancelled' && order.paymentStatus === 'paid') {
    throw badRequest('Paid orders require a refund workflow before cancellation.', 409);
  }
  if (next !== 'cancelled' && order.paymentMethod !== 'cash_on_delivery' && order.paymentStatus !== 'paid') {
    throw badRequest('Online payment has not been confirmed.', 409);
  }
}

function validateShipping(address, deliveryType) {
  if (!['standard', 'express'].includes(deliveryType)) throw badRequest('Invalid delivery type.');
  for (const key of ['recipientName', 'street', 'phone', 'governorate', 'area', 'building']) {
    if (!address || typeof address[key] !== 'string' || !address[key].trim() || address[key].length > 300) {
      throw badRequest(`Valid shipping ${key} is required.`);
    }
  }
  if (!/^(?:\+20|0)1[0125]\d{8}$/.test(address.phone)) throw badRequest('Enter a valid Egyptian mobile number.');
  for (const key of ['id', 'label', 'apartment', 'floor', 'landmark', 'notes']) {
    if (address[key] != null && (typeof address[key] !== 'string' || address[key].length > 500)) {
      throw badRequest(`Invalid address ${key}.`);
    }
  }
  for (const [key, limit] of [['latitude', 90], ['longitude', 180]]) {
    if (address[key] != null && (typeof address[key] !== 'number' || !Number.isFinite(address[key]) || Math.abs(address[key]) > limit)) {
      throw badRequest(`Invalid address ${key}.`);
    }
  }
  if (address.isDefault != null && typeof address.isDefault !== 'boolean') throw badRequest('Invalid address flag.');
}

function verifyPaymentOrder(order, payload, integrationIds) {
  if (!['paymob_card', 'paymob_wallet'].includes(order.paymentMethod) ||
      payload.currency !== 'EGP' || Number(payload.amount_cents) !== Math.round(order.totalAmount * 100) ||
      !integrationIds.includes(String(payload.integration_id)) ||
      (order.paymobOrderId && String(payload.order?.id) !== order.paymobOrderId)) {
    throw badRequest('Payment does not match the order.', 409);
  }
}

module.exports = { badRequest, normalizeItems, validateOrderTransition, validateShipping, verifyPaymentOrder };
