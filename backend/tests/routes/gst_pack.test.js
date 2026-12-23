const request = require('supertest');

const { makeDbMock } = require('../helpers/db');
const { mockPool, mockRequest } = makeDbMock();

jest.mock('../../src/db', () => mockPool);
jest.mock('../../src/middleware/rateLimiter', () => require('../helpers/noRateLimit'));

const app = require('../../src/server');
const { authHeader } = require('../helpers/auth');

const BUYER = '29AAGCB7383J1Z4';

/** Answer each of the route's queries by what it reads. */
function db({ gst = true } = {}) {
  mockRequest.query.mockImplementation((sqlText) => {
    const s = String(sqlText);
    let rs = [];
    if (/FROM businesses/.test(s)) {
      rs = [{ name: 'Shop', gst_number: '27AAPFU0939F1ZV', state: 'Maharashtra', gst_enabled: gst, default_sac_code: null }];
    } else if (/status = 'voided'/.test(s)) rs = [{ bill_number: 'INV-0002' }];
    else if (/FROM bills b/.test(s)) {
      // One invoice, two lines → two flat rows.
      const head = { id: 'b1', bill_number: 'INV-0001', finalized_at: new Date('2026-12-05T10:00:00Z'),
        customer_name: 'Acme', customer_address: null, customer_gstin: BUYER, supply_type: 'B2B',
        subtotal: 200, discount_amount: 0, total: 223, round_off: 0, charges_amount: 0 };
      rs = [
        { ...head, line_id: 'l1', item_name: 'Soap', hsn_code: '3401', unit: 'piece', quantity: 1, unit_price: 100, line_total: 118, tax_rate: 18 },
        { ...head, line_id: 'l2', item_name: 'Rice', hsn_code: '1006', unit: 'kg', quantity: 1, unit_price: 100, line_total: 105, tax_rate: 5 },
      ];
    }
    return Promise.resolve({ recordset: rs, rowsAffected: [rs.length] });
  });
}

const get = (month, role = 'owner') =>
  request(app).get(`/api/reports/gst-pack${month ? `?month=${month}` : ''}`).set(authHeader({ role }));

describe('GET /api/reports/gst-pack', () => {
  test('rejects a bad month', async () => {
    db();
    expect((await get('2026-13')).status).toBe(400);
    expect((await get()).status).toBe(400);
  });

  test('owner only', async () => {
    db();
    expect((await get('2026-12', 'cashier')).status).toBe(403);
  });

  test('409 when GST is off', async () => {
    db({ gst: false });
    expect((await get('2026-12')).status).toBe(409);
  });

  test('builds the pack from the month\'s rows', async () => {
    db();
    const res = await get('2026-12');
    expect(res.status).toBe(200);
    expect(res.body.gstr1.b2b).toHaveLength(2);
    expect(res.body.gstr1.b2b[0]).toMatchObject({ gstin: BUYER, pos: '29-Karnataka', invoice_value: 223 });
    expect(res.body.gstr1.docs[0]).toMatchObject({ from: 'INV-0001', to: 'INV-0002', total: 2, cancelled: 1 });
    expect(res.body.portal_json.fp).toBe('122026');
    expect(res.body.gstr3b.title).toBe('GSTR-3B Detailed Report');
  });

  test('reads the whole calendar month', async () => {
    db();
    await get('2026-02');
    expect(mockRequest.inputs.from_date).toBe('2026-02-01');
    expect(mockRequest.inputs.to_date).toBe('2026-02-28');
  });

  // A voided held order (never finalized) never got an invoice number, so it
  // must not be reported as a cancelled invoice in Table 13.
  test('cancelled invoices are only ones that were issued', async () => {
    db();
    await get('2026-12');
    const voided = mockRequest.query.mock.calls.map((c) => String(c[0]))
      .find((s) => /status = 'voided'/.test(s));
    expect(voided).toMatch(/finalized_at IS NOT NULL/);
  });
});
