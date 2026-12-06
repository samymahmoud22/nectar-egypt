const { test } = require('node:test');
const assert = require('node:assert/strict');
const { normalizeItems, validateOrderTransition, validateShipping, verifyPaymentOrder } = require('./order_logic');

test('duplicate product lines are merged before checking inventory', () => {
  assert.deepEqual(normalizeItems([{productId: 1, quantity: 3}, {productId: 1, quantity: 4}]), [{productId: 1, quantity: 7}]);
});
test('invalid and excessive quantities are rejected', () => {
  for (const items of [[], [null], [{productId: 1, quantity: -1}], [{productId: 1, quantity: 0.5}], [{productId: 1, quantity: 10001}], [{productId: '1', quantity: 1}]]) {
    assert.throws(() => normalizeItems(items));
  }
});
test('orders cannot skip delivery steps or reopen after cancellation', () => {
  const order = { status: 'confirmed', paymentMethod: 'cash_on_delivery', paymentStatus: 'pending' };
  validateOrderTransition(order, 'preparing');
  validateOrderTransition(order, 'cancelled');
  assert.throws(() => validateOrderTransition(order, 'delivered'));
  assert.throws(() => validateOrderTransition({...order, status: 'cancelled'}, 'confirmed'));
  assert.throws(() => validateOrderTransition(order, 'invalid'));
});
test('unpaid online orders cannot be manually confirmed; paid orders need a refund', () => {
  const order = { status: 'pending', paymentMethod: 'paymob_card', paymentStatus: 'pending' };
  assert.throws(() => validateOrderTransition(order, 'confirmed'));
  assert.throws(() => validateOrderTransition({...order, status: 'confirmed', paymentStatus: 'paid'}, 'cancelled'));
});
test('shipping requires a complete address and supported delivery type', () => {
  const address = {recipientName: 'Ahmed', street: 'Main street', phone: '+201012345678', governorate: 'Cairo', area: 'Nasr City', building: '12'};
  validateShipping(address, 'standard');
  assert.throws(() => validateShipping(address, 'free'));
  assert.throws(() => validateShipping({...address, phone: '123'}, 'standard'));
});
test('signed payments must still match amount, currency, integration and provider order', () => {
  const order = {paymentMethod: 'paymob_card', totalAmount: 123.45, paymobOrderId: '22'};
  const payload = {currency: 'EGP', amount_cents: 12345, integration_id: 7, order: {id: 22}};
  verifyPaymentOrder(order, payload, ['7']);
  for (const wrong of [{amount_cents: 1}, {currency: 'USD'}, {integration_id: 8}, {order: {id: 23}}]) {
    assert.throws(() => verifyPaymentOrder(order, {...payload, ...wrong}, ['7']));
  }
});
