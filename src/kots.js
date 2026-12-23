// Kitchen Order Tickets (migration 096).
//
// A KOT is what a held order sends to the kitchen in one go. The server issues
// it, by comparing the order's dishes now with everything already sent, and
// one device (the KOT printer) prints it — see routes/kitchen.js.

const crypto = require('crypto');
const sql = require('mssql');
const { BUSINESS_DATE_SQL } = require('./stockLedger');

const n = (v) => Number(v) || 0;
// Quantities are DECIMAL(10,2); compare in hundredths so 0.1 + 0.2 is 0.3.
const cents = (v) => Math.round(n(v) * 100);

/**
 * What changed since the kitchen was last told, per dish.
 * `rows` are dishes keyed by item + variant + name with `cur` (on the order
 * now) and `sent` (sum of every KOT so far). `closing` = the order is gone,
 * so everything sent comes back.
 * @returns {{ add: object[], cancel: object[] }} quantities: + on add, − on cancel
 */
function kotDelta(rows, { closing = false } = {}) {
  const add = [];
  const cancel = [];
  for (const r of rows) {
    if (!r.item_name) continue; // the OUTER APPLY's empty row: no dishes at all
    const diff = (closing ? 0 : cents(r.cur)) - cents(r.sent);
    const line = { item_id: r.item_id || null, variant_id: r.variant_id || null, item_name: r.item_name };
    if (diff > 0) add.push({ ...line, quantity: diff / 100 });
    else if (diff < 0) cancel.push({ ...line, quantity: diff / 100 });
  }
  return { add, cancel };
}

// Each dish once: what the order has now beside what the kitchen was sent.
// One row even for a bill with no dishes (OUTER APPLY), so the status and the
// KOT count always come back.
const DISHES_SQL = `
  SELECT b.status AS bill_status, bs.business_type,
         (SELECT COUNT(*) FROM kots k WHERE k.bill_id = b.id) AS kot_count,
         d.item_id, d.variant_id, d.item_name, d.cur, d.sent
  FROM bills b
  JOIN businesses bs ON bs.id = b.business_id
  OUTER APPLY (
    SELECT u.item_id, u.variant_id, u.item_name, SUM(u.cur) AS cur, SUM(u.sent) AS sent
    FROM (
      SELECT bi.item_id, bi.variant_id, bi.item_name, bi.quantity AS cur, 0 AS sent
      FROM bill_items bi WHERE bi.bill_id = b.id
      UNION ALL
      SELECT ki.item_id, ki.variant_id, ki.item_name, 0, ki.quantity
      FROM kot_items ki JOIN kots k ON k.id = ki.kot_id WHERE k.bill_id = b.id
    ) u
    GROUP BY u.item_id, u.variant_id, u.item_name
  ) d
  WHERE b.id = @bill_id AND b.business_id = @business_id`;

/** Write one KOT and its dishes; returns it with its daily number. */
async function insertKot(transaction, businessId, billId, kind, lines, { userId, reason }) {
  const id = crypto.randomUUID();
  const req = transaction.request()
    .input('id', sql.UniqueIdentifier, id)
    .input('business_id', sql.UniqueIdentifier, businessId)
    .input('bill_id', sql.UniqueIdentifier, billId)
    .input('kind', sql.NVarChar(10), kind)
    .input('reason', sql.NVarChar(200), reason ? String(reason).slice(0, 200) : null)
    .input('created_by', sql.UniqueIdentifier, userId || null)
    .input('at', sql.DateTime2, null);
  const values = lines.map((l, i) => {
    req.input(`item_id${i}`, sql.UniqueIdentifier, l.item_id)
      .input(`variant_id${i}`, sql.UniqueIdentifier, l.variant_id)
      .input(`item_name${i}`, sql.NVarChar(200), l.item_name)
      .input(`qty${i}`, sql.Decimal(10, 2), l.quantity);
    return `(@id, @item_id${i}, @variant_id${i}, @item_name${i}, @qty${i})`;
  });
  // Numbered on the business row lock, like bill numbers (billNumber.js), so
  // two waiters saving at once cannot draw the same KOT number.
  const result = await req.query(`
    SET NOCOUNT ON;
    DECLARE @lock UNIQUEIDENTIFIER;
    SELECT @lock = id FROM businesses WITH (UPDLOCK, ROWLOCK) WHERE id = @business_id;
    DECLARE @bd DATE = ${BUSINESS_DATE_SQL};
    DECLARE @no INT = (SELECT ISNULL(MAX(kot_no), 0) + 1 FROM kots
                       WHERE business_id = @business_id AND business_date = @bd);
    INSERT INTO kots (id, business_id, bill_id, kot_no, business_date, kind, reason, created_by)
    VALUES (@id, @business_id, @bill_id, @no, @bd, @kind, @reason, @created_by);
    INSERT INTO kot_items (kot_id, item_id, variant_id, item_name, quantity)
    VALUES ${values.join(', ')};
    SET NOCOUNT OFF;
    SELECT @no AS kot_no;`);
  const kotNo = n((result.recordset && result.recordset[0] || {}).kot_no);
  return { id, kot_no: kotNo, kind, reason: reason || null, items: lines };
}

/**
 * Send the kitchen what changed on held order `billId`, inside the caller's
 * transaction. Returns the KOTs written (none when nothing changed).
 *
 * @param {object} o
 * @param {string} [o.userId]   who sent it; null for a QR diner / online order
 * @param {string} [o.reason]   why, when a sent dish was reduced or removed. The
 *   app asks before saving; missing anyway (an older app, a dish edited
 *   elsewhere), the cancel still goes out — the save has already closed the
 *   order screen, so refusing it would lose the waiter's edit.
 * @param {boolean} [o.closing] the order is being cancelled: take back all of it
 * @param {boolean} [o.addOnly] only send additions (a QR diner adds, never takes away)
 */
async function issueKot(transaction, businessId, billId, { userId = null, reason = null, closing = false, addOnly = false } = {}) {
  const result = await transaction.request()
    .input('bill_id', sql.UniqueIdentifier, billId)
    .input('business_id', sql.UniqueIdentifier, businessId)
    .query(DISHES_SQL);
  const rows = result.recordset || [];
  if (rows.length === 0) return [];
  // Only a held order talks to the kitchen; a settled bill never does. A shop
  // (retail) holds orders too, but has no kitchen to tell.
  if (rows[0].business_type === 'retail') return [];
  if (!closing && rows[0].bill_status !== 'draft') return [];

  const { add, cancel } = kotDelta(rows, { closing });
  const takeBack = addOnly ? [] : cancel;

  const kots = [];
  if (add.length > 0) {
    const kind = n(rows[0].kot_count) === 0 ? 'new' : 'addon';
    kots.push(await insertKot(transaction, businessId, billId, kind, add, { userId }));
  }
  if (takeBack.length > 0) {
    kots.push(await insertKot(transaction, businessId, billId, 'cancel', takeBack,
      { userId, reason: String(reason || '').trim() || (closing ? 'Order cancelled' : 'Not given') }));
  }
  return kots;
}

module.exports = { issueKot, kotDelta };
