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
});
