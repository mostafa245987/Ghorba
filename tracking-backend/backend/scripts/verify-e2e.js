/* eslint-disable no-console */
/**
 * End-to-End Verification Script for the Moghtareb Tracking Backend.
 *
 * Requires:
 *   1. MongoDB running and `.env` configured
 *   2. `npm run seed` executed
 *   3. Server running (`npm run dev` or `npm start`)
 *
 * Usage:
 *   npm run test:e2e
 *   # or override base URL:
 *   BASE_URL=http://localhost:5000 npm run test:e2e
 */
const assert = require('assert');
const { io } = require('socket.io-client');

const BASE_URL = (process.env.BASE_URL || 'http://localhost:5000').replace(/\/$/, '');
const API_URL = `${BASE_URL}/api`;
const DEMO_PASSWORD = process.env.SEED_DEMO_PASSWORD || 'Moghtareb@123';
const UNIQUE = Date.now().toString().slice(-6);

const results = [];
const record = (name, ok, detail = '') => {
  results.push({ name, ok, detail });
  console.log(`${ok ? 'PASS' : 'FAIL'} - ${name}${detail ? ` (${detail})` : ''}`);
};

const apiRequest = async (path, { method = 'GET', token = null, body = null } = {}) => {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;

  const res = await fetch(`${API_URL}${path}`, {
    method,
    headers,
    ...(body !== null ? { body: JSON.stringify(body) } : {}),
  });

  const json = await res.json().catch(() => ({}));
  return { status: res.status, json };
};

const waitForEvent = (socket, eventName, timeoutMs = 4000) =>
  new Promise((resolve, reject) => {
    const timer = setTimeout(() => {
      reject(new Error(`Timed out waiting for socket event "${eventName}"`));
    }, timeoutMs);
    socket.once(eventName, (payload) => {
      clearTimeout(timer);
      resolve(payload);
    });
  });

const emitWithAck = (socket, eventName, payload, timeoutMs = 4000) =>
  new Promise((resolve, reject) => {
    const timer = setTimeout(() => {
      reject(new Error(`Timed out waiting for ack of "${eventName}"`));
    }, timeoutMs);
    socket.emit(eventName, payload, (response) => {
      clearTimeout(timer);
      resolve(response);
    });
  });

const connectSocket = (token) =>
  new Promise((resolve, reject) => {
    const socket = io(BASE_URL, {
      auth: { token },
      transports: ['websocket'],
      reconnection: false,
      timeout: 5000,
    });
    socket.once('connect', () => resolve(socket));
    socket.once('connect_error', (err) => reject(err));
  });

const run = async () => {
  const socketsToClose = [];
  try {
    // 1. Health Check
    const health = await apiRequest('/health');
    assert.strictEqual(health.status, 200);
    assert.strictEqual(health.json.database, 'connected');
    record('GET /api/health', true, `db=${health.json.database}`);

    // 2. Unauthenticated & invalid token checks
    const noToken = await apiRequest('/orders/9284');
    assert.strictEqual(noToken.status, 401);
    const badToken = await apiRequest('/orders/9284', { token: 'invalid.jwt.token' });
    assert.strictEqual(badToken.status, 401);
    record('Auth guards (missing/invalid JWT -> 401)', true);

    // 3. Seeded Customer, Technician, Support logins
    const custLogin = await apiRequest('/auth/login', {
      method: 'POST',
      body: { email: 'customer@moghtareb.app', password: DEMO_PASSWORD },
    });
    assert.strictEqual(custLogin.status, 200);
    const customerToken = custLogin.json.data.token;

    const techLogin = await apiRequest('/auth/login', {
      method: 'POST',
      body: { email: 'tech@moghtareb.app', password: DEMO_PASSWORD },
    });
    assert.strictEqual(techLogin.status, 200);
    const technicianToken = techLogin.json.data.token;
    const seededTechId = techLogin.json.data.technician._id;

    const supportLogin = await apiRequest('/auth/login', {
      method: 'POST',
      body: { email: 'support@moghtareb.app', password: DEMO_PASSWORD },
    });
    assert.strictEqual(supportLogin.status, 200);
    const supportToken = supportLogin.json.data.token;
    record('Login (customer, technician, support)', true);

    // 4. Current user profile
    const me = await apiRequest('/auth/me', { token: customerToken });
    assert.strictEqual(me.status, 200);
    assert.strictEqual(me.json.data.user.password, undefined);
    record('GET /api/auth/me (password excluded)', true);

    // 5. Register outsider customer & new technician
    const outsiderPhone = `011${UNIQUE}01`;
    const outsiderReg = await apiRequest('/auth/register', {
      method: 'POST',
      body: {
        fullName: 'E2E Outsider',
        email: `outsider.${UNIQUE}@example.com`,
        phone: outsiderPhone,
        password: 'StrongPassword@123',
        role: 'customer',
      },
    });
    assert.strictEqual(outsiderReg.status, 201);
    const outsiderToken = outsiderReg.json.data.token;

    const newTechPhone = `012${UNIQUE}02`;
    const newTechReg = await apiRequest('/auth/register', {
      method: 'POST',
      body: {
        fullName: 'E2E Technician',
        email: `tech.${UNIQUE}@example.com`,
        phone: newTechPhone,
        password: 'StrongPassword@123',
        role: 'technician',
        technicianProfile: {
          displayName: 'فني اختبار',
          title: 'سباكة معتمد',
          skills: ['سباكة'],
          neighborhood: 'المعادي',
        },
      },
    });
    assert.strictEqual(newTechReg.status, 201);
    record('Register (customer + technician)', true);

    // 6. Technician listing & profile (no securityCode leak)
    const techList = await apiRequest('/technicians', { token: customerToken });
    assert.strictEqual(techList.status, 200);
    assert(Array.isArray(techList.json.data) && techList.json.data.length >= 1);
    const techProfile = await apiRequest(`/technicians/${seededTechId}`, { token: customerToken });
    assert.strictEqual(techProfile.status, 200);
    assert.strictEqual(techProfile.json.data.securityCode, undefined);
    record('GET /api/technicians & /:techId', true);

    // 7. Create a dedicated test order (keeps seeded #9284 clean)
    const createdOrder = await apiRequest('/orders', {
      method: 'POST',
      token: customerToken,
      body: {
        technicianId: seededTechId,
        serviceCategory: 'سباكة وكهرباء',
        orderType: 'emergency',
        issueDescription: 'اختبار تكامل شامل للنظام',
        customerAddress: { label: 'ش 10', street: 'شارع 10', neighborhood: 'المعادي', city: 'القاهرة' },
        customerLocation: { lat: 29.9602, lng: 31.2584 },
      },
    });
    assert.strictEqual(createdOrder.status, 201);
    const orderId = createdOrder.json.data.id;
    const securityCode = createdOrder.json.data.technician.securityCode;
    assert(securityCode && /^MGT-\d{4}$/.test(securityCode));
    record('POST /api/orders (returns securityCode to owner)', true, `orderId=${orderId}`);

    // 8. List orders, invalid ID, outsider authorization check
    const myOrders = await apiRequest('/orders', { token: customerToken });
    assert.strictEqual(myOrders.status, 200);
    const badId = await apiRequest('/orders/not-valid-id!', { token: customerToken });
    assert.strictEqual(badId.status, 400);
    const outsiderAccess = await apiRequest(`/orders/${orderId}`, { token: outsiderToken });
    assert.strictEqual(outsiderAccess.status, 403);
    record('Order list, invalid ID (400), cross-user block (403)', true);

    // 9. Technician endpoint & security code isolation
    const custTechView = await apiRequest(`/orders/${orderId}/technician`, { token: customerToken });
    assert.strictEqual(custTechView.status, 200);
    assert.strictEqual(custTechView.json.data.securityCode, securityCode);

    const techOwnView = await apiRequest(`/orders/${orderId}/technician`, { token: technicianToken });
    assert.strictEqual(techOwnView.status, 200);
    assert.strictEqual(techOwnView.json.data.securityCode, undefined);
    record('GET /api/orders/:id/technician (securityCode customer-only)', true);

    // 10. Security code verification
    const wrongVerify = await apiRequest(`/orders/${orderId}/verify-code`, {
      method: 'POST',
      token: technicianToken,
      body: { code: securityCode === 'MGT-0000' ? 'MGT-0001' : 'MGT-0000' },
    });
    assert.strictEqual(wrongVerify.status, 400);
    const rightVerify = await apiRequest(`/orders/${orderId}/verify-code`, {
      method: 'POST',
      token: technicianToken,
      body: { code: securityCode },
    });
    assert.strictEqual(rightVerify.status, 200);
    assert.strictEqual(rightVerify.json.data.verified, true);
    record('POST /api/orders/:id/verify-code (rejects wrong, accepts right)', true);

    // 11. Socket.IO two-client + outsider authorization test
    const customerSocket = await connectSocket(customerToken);
    socketsToClose.push(customerSocket);
    const technicianSocket = await connectSocket(technicianToken);
    socketsToClose.push(technicianSocket);
    const outsiderSocket = await connectSocket(outsiderToken);
    socketsToClose.push(outsiderSocket);

    const custJoin = await emitWithAck(customerSocket, 'order:join', { orderId });
    assert.strictEqual(custJoin.success, true);
    const techJoin = await emitWithAck(technicianSocket, 'order:join', { orderId });
    assert.strictEqual(techJoin.success, true);
    const outsiderJoin = await emitWithAck(outsiderSocket, 'order:join', { orderId });
    assert.strictEqual(outsiderJoin.success, false);
    record('Socket.IO auth & authorized room join (outsider denied)', true);

    // 12. Real-time tracking update (REST + Socket.IO broadcast)
    const invalidLoc = await apiRequest(`/orders/${orderId}/tracking/location`, {
      method: 'PATCH',
      token: technicianToken,
      body: { lat: 999, lng: 31.26 },
    });
    assert.strictEqual(invalidLoc.status, 400);

    const trackingEventPromise = waitForEvent(customerSocket, 'tracking:updated');
    const locUpdate = await apiRequest(`/orders/${orderId}/tracking/location`, {
      method: 'PATCH',
      token: technicianToken,
      body: { lat: 29.9615, lng: 31.2601 },
    });
    assert.strictEqual(locUpdate.status, 200);
    const receivedTracking = await trackingEventPromise;
    assert.strictEqual(receivedTracking.distanceMeters, locUpdate.json.data.distanceMeters);
    assert(receivedTracking.etaMinutes >= 2);
    record('Live tracking update + distance/ETA + Socket.IO broadcast', true, `${receivedTracking.distanceMeters}m / ${receivedTracking.etaMinutes}min`);

    // 13. Status updates + real-time delivery + invalid transition guard
    const badTransition = await apiRequest(`/orders/${orderId}/status`, {
      method: 'PATCH',
      token: technicianToken,
      body: { status: 'completed' },
    });
    assert.strictEqual(badTransition.status, 409);

    const statusEventPromise = waitForEvent(customerSocket, 'order:statusUpdated');
    const onTheWay = await apiRequest(`/orders/${orderId}/status`, {
      method: 'PATCH',
      token: technicianToken,
      body: { status: 'on_the_way', note: 'في الطريق بالسكوتر' },
    });
    assert.strictEqual(onTheWay.status, 200);
    const receivedStatus = await statusEventPromise;
    assert.strictEqual(receivedStatus.status, 'on_the_way');
    record('Order status transition + invalid guard (409) + Socket.IO', true);

    // 14. Real-time chat + history + read receipts
    const chatEventPromise = waitForEvent(technicianSocket, 'chat:message');
    const sentMsg = await apiRequest(`/orders/${orderId}/messages`, {
      method: 'POST',
      token: customerToken,
      body: { content: 'مرحباً، هل وصلت قرب شارع 10؟' },
    });
    assert.strictEqual(sentMsg.status, 201);
    const receivedMsg = await chatEventPromise;
    assert.strictEqual(receivedMsg.content, 'مرحباً، هل وصلت قرب شارع 10؟');

    const msgHistory = await apiRequest(`/orders/${orderId}/messages`, { token: technicianToken });
    assert.strictEqual(msgHistory.status, 200);
    assert(msgHistory.json.data.length >= 1);

    const readReceiptPromise = waitForEvent(customerSocket, 'chat:readReceipt');
    const markRead = await apiRequest(`/orders/${orderId}/messages/read`, {
      method: 'PATCH',
      token: technicianToken,
    });
    assert.strictEqual(markRead.status, 200);
    assert(markRead.json.data.markedCount >= 1);
    await readReceiptPromise;
    record('Chat send, history, read receipt + Socket.IO delivery', true);

    // 15. Invoice retrieval, estimate, payment method selection & Socket.IO
    const invGet = await apiRequest(`/orders/${orderId}/invoice`, { token: customerToken });
    assert.strictEqual(invGet.status, 200);
    assert.strictEqual(invGet.json.data.pricing.inspectionFeeEgp, 50);
    assert.strictEqual(invGet.json.data.warranty.durationDays, 14);

    const invEventPromise = waitForEvent(customerSocket, 'order:invoiceUpdated');
    const invEst = await apiRequest(`/orders/${orderId}/invoice`, {
      method: 'PATCH',
      token: technicianToken,
      body: {
        items: [{ description: 'تغيير محبس مياه', quantity: 1, unitPriceEgp: 200 }],
      },
    });
    assert.strictEqual(invEst.status, 200);
    assert.strictEqual(invEst.json.data.invoice.totalPayableEgp, 150); // 200 - 50 inspection fee
    await invEventPromise;

    const paySelect = await apiRequest(`/orders/${orderId}/invoice`, {
      method: 'PATCH',
      token: customerToken,
      body: { selectedPaymentMethod: 'instapay_wallet', approveEstimate: true },
    });
    assert.strictEqual(paySelect.status, 200);
    assert.strictEqual(paySelect.json.data.pricing.selectedPaymentMethod, 'instapay_wallet');
    record('Invoice (50 EGP fee deduction, 14d warranty, payment method, Socket.IO)', true);

    // 16. Support request lifecycle
    const supportCreate = await apiRequest(`/orders/${orderId}/support`, {
      method: 'POST',
      token: customerToken,
      body: {
        category: 'technician_delay',
        subject: 'اختبار تذكرة دعم',
        description: 'طلب دعم تجريبي للتأكد من حفظ التذكرة في قاعدة البيانات.',
      },
    });
    assert.strictEqual(supportCreate.status, 201);
    const supportId = supportCreate.json.data._id;

    const supportList = await apiRequest(`/orders/${orderId}/support`, { token: customerToken });
    assert.strictEqual(supportList.status, 200);
    assert(supportList.json.data.length >= 1);

    const supportGet = await apiRequest(`/support/${supportId}`, { token: customerToken });
    assert.strictEqual(supportGet.status, 200);

    const supportUpdate = await apiRequest(`/support/${supportId}`, {
      method: 'PATCH',
      token: supportToken,
      body: { status: 'resolved', resolutionNote: 'تمت المعالجة بنجاح' },
    });
    assert.strictEqual(supportUpdate.status, 200);
    assert.strictEqual(supportUpdate.json.data.status, 'resolved');
    record('Support create, list, get, status update', true);

    // 17. Cancellation authorization + Socket.IO + post-cancel guard
    const outsiderCancel = await apiRequest(`/orders/${orderId}/cancel`, {
      method: 'PATCH',
      token: outsiderToken,
      body: { reason: 'محاولة غير مصرحة' },
    });
    assert.strictEqual(outsiderCancel.status, 403);

    const cancelEventPromise = waitForEvent(technicianSocket, 'order:cancelled');
    const cancelled = await apiRequest(`/orders/${orderId}/cancel`, {
      method: 'PATCH',
      token: customerToken,
      body: { reason: 'اختبار إلغاء الطلب قبل وصول الفني' },
    });
    assert.strictEqual(cancelled.status, 200);
    assert.strictEqual(cancelled.json.data.cancellation.isCancelled, true);
    await cancelEventPromise;

    const trackingAfterCancel = await apiRequest(`/orders/${orderId}/tracking/location`, {
      method: 'PATCH',
      token: technicianToken,
      body: { lat: 29.961, lng: 31.26 },
    });
    assert.strictEqual(trackingAfterCancel.status, 409);
    record('Order cancel (403 outsider, 200 owner, Socket.IO, blocks tracking)', true);

    console.log(`\nALL ${results.length} E2E CHECKS PASSED.`);
  } catch (err) {
    console.error('\nE2E TEST FAILED:', err.message);
    process.exitCode = 1;
  } finally {
    socketsToClose.forEach((s) => s.disconnect());
  }
};

run();
