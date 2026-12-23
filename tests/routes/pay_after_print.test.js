const request = require('supertest');

// Pay after print: a draft printed WITHOUT a payment mode (bill handed to the
// table), settled later with whatever the customer actually paid by.
const { makeDbMock } = require('../helpers/db');
const { mockPool, mockRequest } = makeDbMock();

jest.mock('../../src/db', () => mockPool);
jest.mock('../../src/audit', () => ({
  logBillCreated: jest.fn(),
  logBillFinalized: jest.fn(),
  logBillItemsAdded: jest.fn(),
  logBillItemsUpdated: jest.fn(),
  logBillVoided: jest.fn(),
}));

const app = require('../../src/server');
const { authHeader } = require('../helpers/auth');

const BILL_ID  = 'dddddddd-dddd-dddd-dddd-dddddddddddd';
const TABLE_ID = 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee';

const draftBill = {
  id: BILL_ID, bill_number: 'INV-0001', table_id: TABLE_ID, status: 'draft',
  total: 100, payment_mode: 'cash', printed_at: new Date().toISOString(), items: [],
};

beforeEach(() => {
  mockRequest.reset();
});

const sqlOf = (n) => mockRequest.query.mock.calls[n][0];

describe('PUT /api/bills/:id/mark-printed', () => {
  test('stamps printed_at on the draft and shows its table as billed', async () => {
    mockRequest.query
      .mockResolvedValueOnce({ recordset: [{ table_id: TABLE_ID }], rowsAffected: [1] })
      .mockResolvedValueOnce({ recordset: [], rowsAffected: [1] })
      .mockResolvedValueOnce({ recordset: [draftBill], rowsAffected: [1] })
      .mockResolvedValueOnce({ recordset: [], rowsAffected: [0] });

    const res = await request(app)
      .put(`/api/bills/${BILL_ID}/mark-printed`)
      .set(authHeader());

    expect(res.status).toBe(200);
    expect(sqlOf(0)).toMatch(/printed_at = SYSUTCDATETIME\(\)/);
    expect(sqlOf(0)).toMatch(/status = 'draft'/);
    // The printed paper is the invoice: it takes its bill number now.
    expect(sqlOf(0)).toMatch(/bill_number LIKE 'DRAFT-%'/);
    expect(sqlOf(1)).toMatch(/UPDATE tables SET status = 'billed'/);
    // A finalize in between must not leave the table billed with no bill.
    expect(sqlOf(1)).toMatch(/EXISTS[\s\S]*status = 'draft'/);
    expect(res.body.printed_at).toBeTruthy();
  });

  test('a counter bill (no table) leaves tables alone', async () => {
    mockRequest.query
      .mockResolvedValueOnce({ recordset: [{ table_id: null }], rowsAffected: [1] })
      .mockResolvedValueOnce({ recordset: [{ ...draftBill, table_id: null }], rowsAffected: [1] })
      .mockResolvedValueOnce({ recordset: [], rowsAffected: [0] });

    const res = await request(app)
      .put(`/api/bills/${BILL_ID}/mark-printed`)
      .set(authHeader());

    expect(res.status).toBe(200);
    const all = mockRequest.query.mock.calls.map((c) => c[0]).join('\n');
    expect(all).not.toMatch(/UPDATE tables/);
  });

  test('a finalized or missing bill is 404', async () => {
    mockRequest.query.mockResolvedValueOnce({ recordset: [], rowsAffected: [0] });
    const res = await request(app)
      .put(`/api/bills/${BILL_ID}/mark-printed`)
      .set(authHeader());
    expect(res.status).toBe(404);
  });

  test('requires auth', async () => {
    const res = await request(app).put(`/api/bills/${BILL_ID}/mark-printed`);
    expect(res.status).toBe(401);
  });
});

describe('editing a printed draft', () => {
  const ITEM_ID = 'cccccccc-cccc-cccc-cccc-cccccccccccc';
  // Answer each query by what it reads, so the test doesn't depend on the
  // exact order of the many lookups update-items / add-items make.
  function routeQueries() {
    mockRequest.query.mockImplementation((text) => {
      const rows = (recordset) => Promise.resolve({ recordset, rowsAffected: [recordset.length || 1] });
      if (/JOIN businesses bs ON bs\.id = b\.business_id/.test(text)) {
        return rows([{ id: BILL_ID, status: 'draft', inventory_enabled: false,
          round_off_enabled: false, gst_enabled: false, staff_can_edit_price: true,
          batch_tracking_enabled: false, payable: 100 }]);
      }
      if (/FROM items\b/.test(text) && /is_active = 1/.test(text)) {
        return rows([{ id: ITEM_ID, name: 'Rice', price: 50, tax_rate: null,
          price_inclusive_tax: false, hsn_code: null, stock_quantity: 100, low_stock_threshold: 0 }]);
      }
      if (/SELECT b\.id, b\.business_id, b\.bill_number/.test(text)) return rows([draftBill]);
      if (/SET printed_at = NULL/.test(text)) return rows([{ table_id: TABLE_ID }]);
      return rows([]);
    });
  }
  const clearSql = () => mockRequest.query.mock.calls
    .map((c) => c[0]).find((s) => /SET printed_at = NULL/.test(s));

  test('update-items un-prints only when the payable changed', async () => {
    routeQueries();
    const res = await request(app)
      .put(`/api/bills/${BILL_ID}/update-items`)
      .set(authHeader())
      .send({ items: [{ item_id: ITEM_ID, quantity: 1 }] });

    expect(res.status).toBe(200);
    // The app re-sends an unchanged cart on every Hold and before settling —
    // that must not un-print the bill handed to the table.
    expect(clearSql()).toMatch(/total - discount_amount \+ round_off <> @before/);
    expect(clearSql()).toMatch(/UPDATE tables SET status = 'occupied'/);
    expect(mockRequest.inputs.before).toBe(100);
  });

  test('add-items always un-prints (new dishes change the bill)', async () => {
    routeQueries();
    const res = await request(app)
      .put(`/api/bills/${BILL_ID}/add-items`)
      .set(authHeader())
      .send({ items: [{ item_id: ITEM_ID, quantity: 1 }] });

    expect(res.status).toBe(200);
    expect(clearSql()).toBeTruthy();
    expect(mockRequest.inputs.before).toBeNull();
  });
});

describe('settling a printed bill', () => {
  test('finalize records the mode paid by and frees the table', async () => {
    mockRequest.query
      .mockResolvedValueOnce({
        recordset: [{ id: BILL_ID, table_id: TABLE_ID, bill_number: 'INV-0001', payment_mode: 'upi' }],
        rowsAffected: [1],
      })
      .mockResolvedValueOnce({ recordset: [], rowsAffected: [1] })
      .mockResolvedValueOnce({ recordset: [{ ...draftBill, status: 'finalized', payment_mode: 'upi' }], rowsAffected: [1] })
      .mockResolvedValueOnce({ recordset: [], rowsAffected: [0] });

    const res = await request(app)
      .put(`/api/bills/${BILL_ID}/finalize`)
      .set(authHeader())
      .send({ payment_mode: 'upi' });

    expect(res.status).toBe(200);
    expect(mockRequest.inputs.payment_mode).toBe('upi');
    expect(sqlOf(1)).toMatch(/UPDATE tables SET status = 'empty'/);
  });
});
