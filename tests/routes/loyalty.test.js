const request = require('supertest');
const { makeDbMock } = require('../helpers/db');
const { mockPool, mockRequest } = makeDbMock();

jest.mock('../../src/db', () => mockPool);
jest.mock('../../src/customers', () => ({
  ...jest.requireActual('../../src/customers'),
  upsertCustomer: jest.fn(() => Promise.resolve()),
  syncCustomers: jest.fn(() => Promise.resolve()),
  customersAllowed: jest.fn(async () => true),
}));

const app = require('../../src/server');
const { authHeader } = require('../helpers/auth');

const C1 = '11111111-1111-1111-1111-111111111111';
const owner = () => authHeader({ role: 'owner' });

beforeEach(() => mockRequest.reset());

describe('settings', () => {
  test('cashier can read but not write', async () => {
    mockRequest.recordset = [];
    expect((await request(app).get('/api/loyalty/settings').set(authHeader({ role: 'cashier' }))).status).toBe(200);
    const put = await request(app).put('/api/loyalty/settings').set(authHeader({ role: 'cashier' })).send({ enabled: true });
    expect(put.status).toBe(403);
  });

  test('defaults when never configured', async () => {
    const res = await request(app).get('/api/loyalty/settings').set(owner());
    expect(res.body).toMatchObject({ enabled: false, earn_points: 200, earn_per_amount: 1000, point_value: 1 });
  });

  test.each([
    [{ earn_points: 0 }], [{ earn_points: 1.5 }], [{ point_value: -1 }], [{ max_redeem_pct: 101 }],
  ])('rejects %j', async (body) => {
    const res = await request(app).put('/api/loyalty/settings').set(owner()).send(body);
    expect(res.status).toBe(400);
  });
});

describe('adjust', () => {
  test('needs a note and a whole non-zero number', async () => {
    const a = await request(app).post(`/api/loyalty/customers/${C1}/adjust`).set(owner()).send({ points: 50 });
    const b = await request(app).post(`/api/loyalty/customers/${C1}/adjust`).set(owner()).send({ points: 0, note: 'x' });
    expect([a.status, b.status]).toEqual([400, 400]);
  });

  test('unknown customer → 404', async () => {
    mockRequest.rowsAffected = [0];
    const res = await request(app).post(`/api/loyalty/customers/${C1}/adjust`).set(owner()).send({ points: 50, note: 'gift' });
    expect(res.status).toBe(404);
  });
});

describe('customer profile update', () => {
  test('rejects a bad date and an empty body', async () => {
    const a = await request(app).put(`/api/customers/${C1}`).set(owner()).send({ birthday: '12/05/1990' });
    const b = await request(app).put(`/api/customers/${C1}`).set(owner()).send({});
    expect([a.status, b.status]).toEqual([400, 400]);
  });

  test('saves birthday, anniversary and notes', async () => {
    const res = await request(app).put(`/api/customers/${C1}`).set(owner())
      .send({ birthday: '1990-05-12', anniversary: null, notes: 'window seat' });
    expect(res.status).toBe(200);
    expect(mockRequest.inputs).toMatchObject({ birthday: '1990-05-12', anniversary: null, notes: 'window seat' });
  });

  const put = (body, id = C1) => request(app).put(`/api/customers/${id}`).set(owner()).send(body);

  test("'' clears a date, and blank or null notes clear the notes", async () => {
    expect((await put({ birthday: '', notes: '   ' })).status).toBe(200);
    expect(mockRequest.inputs).toMatchObject({ birthday: null, notes: null });
    mockRequest.reset();
    expect((await put({ notes: null })).status).toBe(200);
    expect(mockRequest.inputs.notes).toBeNull();
  });

  test('only the fields sent are written', async () => {
    await put({ anniversary: '2000-11-02' });
    const q = mockRequest.query.mock.calls[0][0];
    expect(q).toMatch(/anniversary = @anniversary/);
    expect(q).not.toMatch(/birthday =|notes =/);
    // Scoped to the caller's business.
    expect(q).toMatch(/business_id = @business_id/);
  });

  test('notes are trimmed and capped at 500 characters', async () => {
    expect((await put({ notes: 'x'.repeat(501) })).status).toBe(400);
    expect((await put({ notes: `  ${'x'.repeat(500)}  ` })).status).toBe(200);
    expect(mockRequest.inputs.notes).toHaveLength(500);
  });

  test('a month out of range is refused', async () => {
    expect((await put({ birthday: '1990-13-01' })).status).toBe(400);
    expect(mockRequest.query).not.toHaveBeenCalled();
  });

  test('a non-uuid id or a customer of another shop is 404', async () => {
    expect((await put({ notes: 'a' }, 'not-a-uuid')).status).toBe(404);
    expect(mockRequest.query).not.toHaveBeenCalled();
    mockRequest.rowsAffected = [0];
    expect((await put({ notes: 'a' })).status).toBe(404);
  });

  test('a DB failure is a 500', async () => {
    mockRequest.query.mockRejectedValueOnce(new Error('db down'));
    expect((await put({ notes: 'a' })).status).toBe(500);
  });
});
