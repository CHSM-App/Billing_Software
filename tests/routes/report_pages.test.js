const request = require('supertest');

const { makeDbMock } = require('../helpers/db');
const { mockPool, mockRequest } = makeDbMock();

jest.mock('../../src/db', () => mockPool);

const app = require('../../src/server');
const { authHeader } = require('../helpers/auth');

beforeEach(() => mockRequest.reset());

const get = (path) => request(app).get(`/api/reports/${path}?from=2026-11-01&to=2026-11-30`).set(authHeader());

describe('report pages', () => {
  test('owner only, range checked', async () => {
    const cashier = await request(app)
      .get('/api/reports/tables-report?from=2026-11-01&to=2026-11-30')
      .set(authHeader({ role: 'cashier' }));
    expect(cashier.status).toBe(403);
    const back = await request(app).get('/api/reports/item-sales?from=2026-11-30&to=2026-11-01').set(authHeader());
    expect(back.status).toBe(400);
  });

  test('tables-report: names, averages, idle tables, profit only when costed', async () => {
    mockRequest.recordset = [
      { table_id: 't1', table_number: '1', bills: 4, revenue: '2000', avg_mins: '45.4', cost: '600', costed_net: '1500' },
      { table_id: 't2', table_number: '2', bills: null, revenue: null, avg_mins: null, cost: null, costed_net: null },
      { table_id: null, table_number: null, bills: 2, revenue: '300', avg_mins: '3', cost: null, costed_net: null },
    ];
    const res = await get('tables-report');
    expect(res.status).toBe(200);
    const [t1, counter, t2] = res.body.rows;
    expect(t1).toMatchObject({ name: '1', bills: 4, revenue: 2000, avg_bill: 500, profit: 900, avg_mins: 45 });
    expect(counter).toMatchObject({ name: 'No table', profit: null });
    expect(t2).toMatchObject({ name: '2', bills: 0, revenue: 0 });
    expect(res.body.summary).toEqual({ bills: 6, revenue: 2300, avg_bill: 383.33, profit: 900, idle_tables: 1 });
    expect(res.body.series).toEqual([{ label: '1', value: 2000 }, { label: 'No table', value: 300 }]);
  });

  test('item-sales ranks by sales, shares add to 100, counts unsold', async () => {
    mockRequest.recordset = [
      { item_id: 'a', name: 'Tea', qty: '50', sales: '500', bills: 40, major_category: 'Drinks', category: 'Hot' },
      { item_id: 'b', name: 'Dosa', qty: '20', sales: '1500', bills: 18, major_category: 'Food', category: null },
      { item_id: 'c', name: 'Soup', qty: 0, sales: 0, bills: 0, major_category: 'Food', category: null },
    ];
    const res = await get('item-sales');
    expect(res.status).toBe(200);
    expect(res.body.rows.map((x) => [x.name, x.rank, x.share])).toEqual([
      ['Dosa', 1, 75], ['Tea', 2, 25], ['Soup', 3, 0],
    ]);
    expect(res.body.summary).toEqual({ sales: 2000, qty: 70, items_sold: 2, not_sold: 1 });
    expect(res.body.series.map((x) => x.label)).toEqual(['Dosa', 'Tea']);
  });

  test('category-sales groups by major → category', async () => {
    mockRequest.recordset = [
      { item_id: 'a', name: 'Tea', qty: '50', sales: '500', bills: 40, major_category: 'Drinks', category: 'Hot' },
      { item_id: 'b', name: 'Dosa', qty: '20', sales: '1500', bills: 18, major_category: 'Food', category: null },
      { item_id: 'c', name: 'Soup', qty: 0, sales: 0, bills: 0, major_category: 'Food', category: null },
      { item_id: 'd', name: 'Misc', qty: '1', sales: '0', bills: 1, major_category: null, category: null },
    ];
    const res = await get('category-sales');
    expect(res.status).toBe(200);
    expect(res.body.rows[0]).toEqual({
      major_category: 'Food', category: '–', items: 2, items_sold: 1, qty: 20, sales: 1500, share: 75,
    });
    expect(res.body.rows.find((x) => x.major_category === 'Uncategorised').items).toBe(1);
    expect(res.body.series).toEqual([{ label: 'Food', value: 1500 }, { label: 'Drinks', value: 500 }]);
  });
});
