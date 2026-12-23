const request = require('supertest');
const jwt = require('jsonwebtoken');

const { makeDbMock } = require('../helpers/db');
const { mockPool, mockRequest, mockTransaction } = makeDbMock();
// The QR route opens its own transaction with `new sql.Transaction(pool)`.
mockPool.sql.Transaction = jest.fn(() => mockTransaction);

jest.mock('../../src/db', () => mockPool);
jest.mock('../../src/middleware/rateLimiter', () => require('../helpers/noRateLimit'));
jest.mock('../../src/realtime', () => ({ attach: jest.fn(), broadcast: jest.fn() }));
jest.mock('../../src/fcm', () => new Proxy({}, { get: () => jest.fn(() => Promise.resolve()) }));
jest.mock('../../src/customers', () => ({
  ...jest.requireActual('../../src/customers'),
  upsertCustomer: jest.fn(() => Promise.resolve()),
}));
jest.mock('../../src/kots', () => ({ ...jest.requireActual('../../src/kots'), issueKot: jest.fn() }));
jest.mock('../../src/menuPricing', () => ({
  ...jest.requireActual('../../src/menuPricing'),
  priceLines: jest.fn(),
}));
jest.mock('../../src/billNumber', () => ({
  ...jest.requireActual('../../src/billNumber'),
  nextOrderNo: jest.fn(),
}));

const app = require('../../src/server');
const { publicTokenSecret } = require('../../src/auth');
const { broadcast } = require('../../src/realtime');
const { issueKot } = require('../../src/kots');
const { priceLines } = require('../../src/menuPricing');
const { nextOrderNo } = require('../../src/billNumber');

const QR = 'qr-token-1';
const TABLE_ID = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const BIZ = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
const BILL_ID = 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee';
const ITEM_ID = 'cccccccc-cccc-cccc-cccc-cccccccccccc';
const PHONE = '9876543210';

const token = (phone = PHONE) => jwt.sign(
  { typ: 'order', phone, table_id: TABLE_ID, business_id: BIZ },
  publicTokenSecret('order'), { expiresIn: '4h' });

const pricedLine = {
  item_id: ITEM_ID, variant_id: null, item_name: 'Masala Dosa',
  quantity: 2, unit_price: 60, tax_rate: 0, line_total: 120,
};

/**
 * Answer the route's queries by what they read. [draft] is the table's open
 * draft (null = none yet); the INSERT returns [created].
 */
function db({ draft = null, created = null, items = [] } = {}) {
  mockRequest.query.mockImplementation((sqlText) => {
    const s = String(sqlText);
    let rs = [];
    if (/FROM tables t/.test(s)) {
      rs = [{ table_id: TABLE_ID, table_number: '4', business_id: BIZ, table_status: 'empty',
        shop_name: 'Cafe', logo_url: null, self_order_enabled: true }];
    } else if (/SELECT TOP 1 id, bill_number, order_no/.test(s)) rs = draft ? [draft] : [];
    else if (/FROM users/.test(s)) rs = [{ id: 'owner-1' }];
    else if (/INSERT INTO bills/.test(s)) rs = created ? [created] : [];
    else if (/FROM bill_items/.test(s)) rs = items;
    return Promise.resolve({ recordset: rs, rowsAffected: [rs.length || 1] });
  });
  mockTransaction.request.mockImplementation(() => ({ ...mockRequest }));
}

const place = (auth = token()) => request(app)
  .post(`/order/${QR}`)
  .set('Authorization', `Bearer ${auth}`)
  .send({ items: [{ item_id: ITEM_ID, quantity: 2 }], name: 'Asha' });

beforeEach(() => {
  mockRequest.reset();
  jest.clearAllMocks();
  priceLines.mockResolvedValue([pricedLine]);
  issueKot.mockResolvedValue([{ id: 'kot-1' }]);
  nextOrderNo.mockResolvedValue(17);
});

describe('POST /order/:qrToken — QR self-order', () => {
  test('a new order starts a draft with an order no, not an invoice number', async () => {
    db({ created: { id: BILL_ID, bill_number: 'DRAFT-1a2b', order_no: 17 } });
    const res = await place();
    expect(res.status).toBe(201);
    expect(res.body).toEqual({ success: true, bill_number: 'DRAFT-1a2b', order_no: 17 });
    expect(nextOrderNo).toHaveBeenCalledWith(mockTransaction, BIZ);
    expect(mockRequest.inputs.order_no).toBe(17);
    // A held order draws its INV number only when it is settled.
    expect(mockRequest.inputs.bill_number).toMatch(/^DRAFT-/);
  });

  test("the diner's dishes go to the kitchen as an add-only KOT", async () => {
    db({ created: { id: BILL_ID, bill_number: 'DRAFT-1a2b', order_no: 17 } });
    await place();
    expect(issueKot).toHaveBeenCalledWith(mockTransaction, BIZ, BILL_ID, { addOnly: true });
    expect(broadcast).toHaveBeenCalledWith(BIZ, { type: 'kot' });
    // The KOT is issued inside the transaction, before it commits.
    expect(issueKot.mock.invocationCallOrder[0])
      .toBeLessThan(mockTransaction.commit.mock.invocationCallOrder[0]);
  });

  test('no KOT issued (nothing new) → no kot broadcast', async () => {
    issueKot.mockResolvedValue([]);
    db({ created: { id: BILL_ID, bill_number: 'DRAFT-1a2b', order_no: 17 } });
    expect((await place()).status).toBe(201);
    expect(broadcast).not.toHaveBeenCalledWith(BIZ, { type: 'kot' });
  });

  test('adding to the same diner\'s running order keeps its order no', async () => {
    db({ draft: { id: BILL_ID, bill_number: 'DRAFT-1a2b', order_no: 9, customer_phone: PHONE, printed_at: null } });
    const res = await place();
    expect(res.status).toBe(201);
    expect(res.body.order_no).toBe(9);
    expect(nextOrderNo).not.toHaveBeenCalled();
  });

  test('a KOT failure rolls the whole order back', async () => {
    issueKot.mockRejectedValue(new Error('kot insert failed'));
    db({ created: { id: BILL_ID, bill_number: 'DRAFT-1a2b', order_no: 17 } });
    expect((await place()).status).toBe(500);
    expect(mockTransaction.rollback).toHaveBeenCalled();
    expect(mockTransaction.commit).not.toHaveBeenCalled();
  });

  test('another diner cannot add to a running order (409, no KOT)', async () => {
    db({ draft: { id: BILL_ID, bill_number: 'DRAFT-1a2b', order_no: 9, customer_phone: '9000000000', printed_at: null } });
    const res = await place();
    expect(res.status).toBe(409);
    expect(res.body.code).toBe('table_busy');
    expect(issueKot).not.toHaveBeenCalled();
  });

  test('an unverified diner is refused before anything is written', async () => {
    db();
    expect((await place('not-a-token')).status).toBe(401);
    expect(mockTransaction.begin).not.toHaveBeenCalled();
  });
});

describe('GET /order/:qrToken/current', () => {
  test("a diner's running order reports its order no", async () => {
    db({
      draft: { id: BILL_ID, bill_number: 'DRAFT-1a2b', order_no: 9, customer_phone: PHONE, printed_at: null },
      items: [{ item_name: 'Masala Dosa', quantity: '2', unit_price: 60, line_total: '120',
        kitchen_status: 'pending', source: 'customer', diner_phone: PHONE }],
    });
    const res = await request(app).get(`/order/${QR}/current`).set('Authorization', `Bearer ${token()}`);
    expect(res.status).toBe(200);
    expect(res.body).toEqual(expect.objectContaining({ verified: true, order_no: 9, total: 120 }));
  });
});
