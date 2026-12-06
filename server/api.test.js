const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
process.env.GCLOUD_PROJECT = 'demo-nectar-test';
const app = require('./index');
let server;
let base;
before(async () => {
  await new Promise((resolve) => {
    server = app.listen(0, '127.0.0.1', resolve);
  });
  base = `http://127.0.0.1:${server.address().port}`;
});
after(async () => { await new Promise((resolve) => server.close(resolve)); });
test('health check works without cloud credentials', async () => {
  const response = await fetch(`${base}/health`);
  assert.equal(response.status, 200);
  assert.equal((await response.json()).ok, true);
});
test('order, review and administrator endpoints reject unauthenticated callers', async () => {
  for (const path of ['/api/orders/cod', '/api/orders/cancel', '/api/admin/orders/status', '/api/products/review', '/api/payments/paymob/intention']) {
    const response = await fetch(`${base}${path}`, {method: 'POST', headers: {'Content-Type': 'application/json'}, body: '{}'});
    assert.equal(response.status, 401, path);
  }
});
