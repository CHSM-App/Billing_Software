const express = require('express');
const { pool, poolConnect, sql } = require('../db');
const { requireAuth } = require('../auth');
const logger = require('../logger');
const { dateRange } = require('../dateUtils');
const { parseRange, ownerOnly } = require('./stock_reports');

// The report pages (app: Reports hub → one page each). Every endpoint takes
// ?from&to and answers the same shape, so one app screen draws them all:
//   { summary: { key: number }, series: [{ label, value }], rows: [{...}] }
// Mounted on /api/reports beside routes/reports.js and stock_reports.js.
const router = express.Router();

const num = (v) => (v == null ? 0 : parseFloat(v));
const r2 = (v) => Math.round(num(v) * 100) / 100;

// Business day: a shop open past midnight (day_end_hour) books its 12:30am
// sales to the day it opened — same rule as item-profit and the stock ledger.
const SHIFT = `DECLARE @shift INT = 60 * ISNULL((SELECT day_end_hour FROM businesses WHERE id = @business_id), 0);`;
const IN_RANGE = (col) => `${col} >= DATEADD(MINUTE, @shift, @from_dt) AND ${col} < DATEADD(MINUTE, @shift, @to_dt)`;

// Ex-tax line value after line and bill discounts (the item-profit rule).
const NET = `bi.quantity * bi.unit_price * CASE WHEN b.subtotal > 0
  THEN (b.subtotal - ISNULL(b.discount_amount, 0)) / b.subtotal ELSE 1 END`;

function rangeRequest(req, r) {
  const { start, end } = dateRange(r.from, r.to);
  return pool.request()
    .input('business_id', sql.UniqueIdentifier, req.user.business_id)
    .input('from_dt', sql.DateTime2, start)
    .input('to_dt', sql.DateTime2, end);
}

/** Wraps a report: range check, owner only, uniform error. */
function report(path, name, build) {
  router.get(path, requireAuth, ownerOnly, async (req, res) => {
    const r = parseRange(req, res);
    if (!r) return;
    try {
      await poolConnect;
      return res.json({ from: r.from, to: r.to, ...(await build(req, r)) });
    } catch (err) {
      logger.error({ err }, `${name} report error`);
      return res.status(500).json({ error: `Failed to generate ${name} report` });
    }
  });
}

// ---------------------------------------------------------------------------
// Table-wise: per dine-in table — bills, money taken, average bill, profit on
// costed lines, and how long a table sat (first order → bill settled). Bills
// with no table (counter / takeaway) are one row; tables with no bills show 0
// so idle tables stand out. Returns are not tied to a table and are left out.
// ---------------------------------------------------------------------------
report('/tables-report', 'table', async (req, r) => {
  const q = await rangeRequest(req, r).query(`
    ${SHIFT}
    -- TB, not B: aliases are case-insensitive, and the inner "bills b" would
    -- shadow it.
    WITH TB AS (
      SELECT b.id, b.table_id, b.total - b.discount_amount + b.round_off AS amt,
             DATEDIFF(MINUTE, b.created_at, b.finalized_at) AS mins
      FROM bills b
      WHERE b.business_id = @business_id AND b.status = 'finalized' AND ${IN_RANGE('b.finalized_at')}
    ),
    A AS (
      SELECT TB.table_id, COUNT(*) AS bills, SUM(TB.amt) AS revenue, AVG(CAST(TB.mins AS FLOAT)) AS avg_mins,
             SUM(c.cost) AS cost, SUM(c.costed_net) AS costed_net
      FROM TB
      OUTER APPLY (
        SELECT SUM(bi.quantity * bi.unit_cost) AS cost,
               SUM(CASE WHEN bi.unit_cost IS NOT NULL THEN ${NET} END) AS costed_net
        FROM bill_items bi JOIN bills b ON b.id = bi.bill_id
        WHERE bi.bill_id = TB.id
      ) c
      GROUP BY TB.table_id
    )
    SELECT t.id AS table_id, t.table_number, A.bills, A.revenue, A.avg_mins, A.cost, A.costed_net
    FROM tables t LEFT JOIN A ON A.table_id = t.id
    WHERE t.business_id = @business_id
    UNION ALL
    -- No table (counter / takeaway), or a table since deleted.
    SELECT A.table_id, NULL, A.bills, A.revenue, A.avg_mins, A.cost, A.costed_net
    FROM A WHERE A.table_id IS NULL
       OR NOT EXISTS (SELECT 1 FROM tables t WHERE t.id = A.table_id)`);

  const rows = q.recordset.map((x) => {
    const bills = num(x.bills);
    const revenue = r2(x.revenue);
    return {
      table_id: x.table_id,
      name: x.table_number ?? (x.table_id ? 'Removed table' : 'No table'),
      bills,
      revenue,
      avg_bill: bills ? r2(revenue / bills) : 0,
      profit: x.cost == null ? null : r2(num(x.costed_net) - num(x.cost)),
      // A counter bill has no seat time.
      avg_mins: x.avg_mins == null || !x.table_id ? null : Math.round(num(x.avg_mins)),
    };
  }).sort((a, b) => b.revenue - a.revenue);

  const bills = rows.reduce((s, x) => s + x.bills, 0);
  const revenue = r2(rows.reduce((s, x) => s + x.revenue, 0));
  return {
    summary: {
      bills,
      revenue,
      avg_bill: bills ? r2(revenue / bills) : 0,
      profit: r2(rows.reduce((s, x) => s + (x.profit || 0), 0)),
      idle_tables: rows.filter((x) => x.table_id && !x.bills).length,
    },
    series: rows.filter((x) => x.bills).map((x) => ({ label: x.name, value: x.revenue })),
    rows,
  };
});

// Every item's sales in the range, plus active items that sold nothing (qty 0)
// so slow movers show up. Returns come off like in item-profit.
async function itemSales(req, r) {
  const q = await rangeRequest(req, r).query(`
    ${SHIFT}
    WITH L AS (
      SELECT bi.bill_id, bi.item_id, bi.variant_id, bi.item_name, bi.quantity, ${NET} AS net
      FROM bill_items bi JOIN bills b ON b.id = bi.bill_id
      WHERE b.business_id = @business_id AND b.status = 'finalized' AND ${IN_RANGE('b.finalized_at')}
      UNION ALL
      SELECT NULL, sri.item_id, sri.variant_id, sri.item_name, -sri.quantity, -sri.net_amount
      FROM sales_return_items sri JOIN sales_returns sr ON sr.id = sri.return_id
      WHERE sr.business_id = @business_id AND ${IN_RANGE('sr.returned_at')}
    ),
    S AS (
      SELECT item_id, variant_id, MAX(item_name) AS name, SUM(quantity) AS qty, SUM(net) AS sales,
             COUNT(DISTINCT bill_id) AS bills
      FROM L
      GROUP BY item_id, variant_id, CASE WHEN item_id IS NULL AND variant_id IS NULL THEN item_name END
    )
    SELECT S.item_id, S.variant_id, S.name, S.qty, S.sales, S.bills, i.major_category, i.category
    FROM S
    LEFT JOIN item_variants v ON v.id = S.variant_id
    LEFT JOIN items i ON i.id = COALESCE(S.item_id, v.item_id)
    UNION ALL
    SELECT i.id, NULL, i.name, 0, 0, 0, i.major_category, i.category
    FROM items i
    WHERE i.business_id = @business_id AND i.is_active = 1
      AND NOT EXISTS (
        SELECT 1 FROM S LEFT JOIN item_variants v ON v.id = S.variant_id
        WHERE COALESCE(S.item_id, v.item_id) = i.id)`);
  return q.recordset.map((x) => ({
    item_id: x.item_id,
    variant_id: x.variant_id,
    name: x.name,
    major_category: x.major_category || null,
    category: x.category || null,
    qty: num(x.qty),
    sales: r2(x.sales),
    bills: num(x.bills),
  }));
}

// ---------------------------------------------------------------------------
// Item sales: best and worst sellers. Rank by sales; share = % of all sales.
// ---------------------------------------------------------------------------
report('/item-sales', 'item sales', async (req, r) => {
  const rows = (await itemSales(req, r)).sort((a, b) => b.sales - a.sales || b.qty - a.qty);
  const total = rows.reduce((s, x) => s + x.sales, 0);
  rows.forEach((x, i) => {
    x.rank = i + 1;
    x.share = total > 0 ? r2((x.sales / total) * 100) : 0;
  });
  return {
    summary: {
      sales: r2(total),
      qty: rows.reduce((s, x) => s + x.qty, 0),
      items_sold: rows.filter((x) => x.qty > 0).length,
      not_sold: rows.filter((x) => x.qty <= 0).length,
    },
    series: rows.slice(0, 10).filter((x) => x.sales > 0).map((x) => ({ label: x.name, value: x.sales })),
    rows,
  };
});

// ---------------------------------------------------------------------------
// Category sales: item sales grouped by major category → category.
// ---------------------------------------------------------------------------
report('/category-sales', 'category sales', async (req, r) => {
  const groups = new Map();
  for (const x of await itemSales(req, r)) {
    const key = `${x.major_category || ''}\u0000${x.category || ''}`;
    const g = groups.get(key) || groups.set(key, {
      major_category: x.major_category || 'Uncategorised',
      category: x.category || '–',
      items: 0, items_sold: 0, qty: 0, sales: 0,
    }).get(key);
    g.items += 1;
    if (x.qty > 0) g.items_sold += 1;
    g.qty += x.qty;
    g.sales = r2(g.sales + x.sales);
  }
  const rows = [...groups.values()].sort((a, b) => b.sales - a.sales);
  const total = rows.reduce((s, x) => s + x.sales, 0);
  rows.forEach((x) => { x.share = total > 0 ? r2((x.sales / total) * 100) : 0; });

  const byMajor = new Map();
  for (const x of rows) byMajor.set(x.major_category, r2((byMajor.get(x.major_category) || 0) + x.sales));
  return {
    summary: { sales: r2(total), categories: rows.length },
    series: [...byMajor].filter(([, v]) => v > 0).map(([label, value]) => ({ label, value })),
    rows,
  };
});

module.exports = router;
