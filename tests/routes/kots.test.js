const request = require('supertest');

const { makeDbMock } = require('../helpers/db');
const { mockPool, mockRequest } = makeDbMock();

jest.mock('../../src/db', () => mockPool);

const app = require('../../src/server');
const { authHeader } = require('../helpers/auth');

const KOT_ID = 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee';

beforeEach(() => mockRequest.reset());

const post = (path, body = {}, role = 'owner') => request(app)
  .post(`/api/kitchen/kots/${KOT_ID}/${path}`)
  .set(authHeader({ role }))
  .send(body);

describe('GET /api/kitchen/kots', () => {
  test('the printer queue: unprinted, recent, numbered KOTs with their dishes', async () => {
    mockRequest.query
      .mockResolvedValueOnce({ recordset: [{ id: KOT_ID, kot_no: 7, kind: 'addon', table_number: '5' }] })
      .mockResolvedValueOnce({ recordset: [{ kot_id: KOT_ID.toUpperCase(), item_name: 'Naan', quantity: '2.00' }] });
    const res = await request(app).get('/api/kitchen/kots?status=unprinted').set(authHeader());
    expect(res.status).toBe(200);
    expect(res.body).toEqual([expect.objectContaining({
      kot_no: 7, items: [{ item_name: 'Naan', quantity: 2 }] })]);
    const q = mockRequest.query.mock.calls[0][0];
    expect(q).toMatch(/k\.printed_at IS NULL/);
    expect(q).toMatch(/k\.kot_no > 0/); // backfilled history never prints
  });

  test('needs a status or a bill', async () => {
    expect((await request(app).get('/api/kitchen/kots').set(authHeader())).status).toBe(400);
  });
});

describe('POST /api/kitchen/kots/:id/claim', () => {
  test('first device wins', async () => {
    const res = await post('claim', { device_id: 'counter-pc' });
    expect(res.status).toBe(200);
    expect(mockRequest.inputs.device).toBe('counter-pc');
    // Only an unprinted slip, and only if unclaimed, ours, or the claim is stale.
    const q = mockRequest.query.mock.calls[0][0];
    expect(q).toMatch(/printed_at IS NULL/);
    expect(q).toMatch(/claimed_at < DATEADD\(SECOND, -@timeout/);
  });

  test('a second device gets 409', async () => {
    mockRequest.rowsAffected = [0];
    expect((await post('claim', { device_id: 'tablet' })).status).toBe(409);
  });

  test('needs a device id', async () => {
    expect((await post('claim', {})).status).toBe(400);
  });
});

describe('KOT state changes', () => {
  test('printed is accepted only from the claiming device', async () => {
    expect((await post('printed', { device_id: 'counter-pc' })).status).toBe(200);
    expect(mockRequest.query.mock.calls[0][0]).toMatch(/claimed_by = @device/);
  });

  test('failed releases the claim for a retry', async () => {
    await post('failed', { device_id: 'counter-pc' });
    expect(mockRequest.query.mock.calls[0][0]).toMatch(/claimed_at = NULL, claimed_by = NULL/);
  });

  test('a waiter can ask for a reprint', async () => {
    expect((await post('reprint', {}, 'server')).status).toBe(200);
    expect(mockRequest.query.mock.calls[0][0]).toMatch(/printed_at = NULL.*reprinted_at = SYSUTCDATETIME\(\)/s);
  });

  test('ack touches only an unacknowledged cancel', async () => {
    await post('ack', {}, 'kitchen');
    expect(mockRequest.query.mock.calls[0][0]).toMatch(/kind = 'cancel' AND acknowledged_at IS NULL/);
  });

  test('unknown KOT → 404', async () => {
    mockRequest.rowsAffected = [0];
    expect((await post('ack')).status).toBe(404);
  });
});
