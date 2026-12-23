// The customer (party) statement: bills, credit payments and returns for one
// phone, with an opening balance and a running balance.
const request = require('supertest');

const { makeDbMock } = require('../helpers/db');
const { mockPool, mockRequest } = makeDbMock();
jest.mock('../../src/db', () => mockPool);

const app = require('../../src/server');
const { authHeader } = require('../helpers/auth');

beforeEach(() => mockRequest.reset());

const URL = '/api/credit/customers/919876543210/statement?from=2026-12-01&to=2026-12-31';

test('runs the balance from the opening through each row', async () => {
  mockRequest.query.mockResolvedValueOnce({
    recordsets: [
      [{ customer_name: 'Ramesh' }],
      [
        { part: 'opening', delta: 100 },
        // Cash bill: sold and paid on one row — nets to 0.
        { part: 'row', dt: new Date('2026-12-02'), kind: 'bill', ref: 'INV-1', mode: 'cash', debit: 300, credit: 300, delta: 0 },
        // Credit bill adds what is owed.
        { part: 'row', dt: new Date('2026-12-03'), kind: 'bill', ref: 'INV-2', mode: 'credit', debit: 450, credit: 0, delta: 450 },
        // A payment takes it off.
        { part: 'row', dt: new Date('2026-12-05'), kind: 'payment', ref: 'INV-2', mode: 'upi', debit: 0, credit: 200, delta: -200, paid_in: null },
      ],
    ],
  });

  const res = await request(app).get(URL).set(authHeader());

  expect(res.status).toBe(200);
  expect(mockRequest.inputs.phone).toBe('9876543210');
  expect(res.body).toMatchObject({
    customer: { name: 'Ramesh', phone: '9876543210' },
    opening: 100,
    closing: 350,
    total_debit: 750,
    total_credit: 500,
  });
  expect(res.body.rows.map((r) => r.balance)).toEqual([100, 550, 350]);
});

test('a bad range is refused', async () => {
  const res = await request(app)
    .get('/api/credit/customers/9876543210/statement?from=2026-12-31&to=2026-12-01')
    .set(authHeader());
  expect(res.status).toBe(400);
});

test('a server cannot see the statement', async () => {
  const res = await request(app).get(URL).set(authHeader({ role: 'server' }));
  expect(res.status).toBe(403);
});
