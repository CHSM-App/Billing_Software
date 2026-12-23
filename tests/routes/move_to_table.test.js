const request = require('supertest');

// Seating an open order at a table (or moving it to another one).
const { makeDbMock } = require('../helpers/db');
const { mockPool, mockRequest } = makeDbMock();

jest.mock('../../src/db', () => mockPool);

const app = require('../../src/server');
const { authHeader } = require('../helpers/auth');

const BILL_ID  = 'dddddddd-dddd-dddd-dddd-dddddddddddd';
const TABLE_ID = 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee';

beforeEach(() => {
  mockRequest.reset();
});

const move = (body) => request(app)
  .put(`/api/bills/${BILL_ID}/table`).set(authHeader()).send(body);

describe('PUT /api/bills/:id/table', () => {
  test('moves the draft, sets the new table by printed state and frees the old one', async () => {
    mockRequest.query
      .mockResolvedValueOnce({ recordset: [{ err: null }], rowsAffected: [] })
      .mockResolvedValueOnce({ recordset: [{ id: BILL_ID, table_id: TABLE_ID, status: 'draft' }], rowsAffected: [1] })
      .mockResolvedValue({ recordset: [], rowsAffected: [0] });

    const res = await move({ table_id: TABLE_ID });

    expect(res.status).toBe(200);
    const q = mockRequest.query.mock.calls[0][0];
    expect(q).toMatch(/status = 'draft'/);
    // Never onto a table that already holds an open bill.
    expect(q).toMatch(/table_busy/);
    expect(q).toMatch(/UPDATE bills SET table_id = @table_id/);
    expect(q).toMatch(/CASE WHEN @printed IS NULL THEN 'occupied' ELSE 'billed' END/);
    expect(q).toMatch(/UPDATE tables SET status = 'empty'[\s\S]*@old/);
  });

  test('a table with an open order is 409', async () => {
    mockRequest.query.mockResolvedValueOnce({ recordset: [{ err: 'table_busy' }], rowsAffected: [] });
    expect((await move({ table_id: TABLE_ID })).status).toBe(409);
  });

  test('a finalized or missing draft is 404', async () => {
    mockRequest.query.mockResolvedValueOnce({ recordset: [{ err: 'not_found' }], rowsAffected: [] });
    expect((await move({ table_id: TABLE_ID })).status).toBe(404);
  });

  test('table_id must be a UUID', async () => {
    expect((await move({ table_id: 'T1' })).status).toBe(400);
    expect((await move({})).status).toBe(400);
  });

  test('requires auth', async () => {
    const res = await request(app).put(`/api/bills/${BILL_ID}/table`).send({ table_id: TABLE_ID });
    expect(res.status).toBe(401);
  });
});
