// =============================================================================
// loyalty.js — points earned on paid bills, redeemed as a bill discount.
//
// The ledger (migration 087) is append-only; a balance is SUM(points).
//
// Earning is a SWEEP, not a hook: sweep() credits every paid, finalized bill
// that has not earned yet, and reverses voided ones. Bills are finalized from
// several routes (create, finalize, credit settlement, online orders) — one
// idempotent sweep covers them all, and a credit bill earns when it is paid.
// The unique (bill_id, kind) index makes a repeat sweep harmless.
//
// Redeeming happens INSIDE the bill's transaction (planRedeem / recordRedeem),
// because it changes what the customer pays.
// =============================================================================

const { pool, poolConnect, sql } = require('./db');
const { canonicalPhone } = require('./customers');
const logger = require('./logger');

const DEFAULTS = {
  enabled: false, earn_points: 200, earn_per_amount: 1000, point_value: 1,
  min_redeem_points: 0, max_redeem_pct: 100,
};

async function getSettings(businessId, runner = pool) {
  await poolConnect;
  const r = await runner.request()
    .input('business_id', sql.UniqueIdentifier, businessId)
    .query('SELECT * FROM loyalty_settings WHERE business_id = @business_id');
  const row = r.recordset[0];
  return row ? { ...DEFAULTS, ...row, enabled: !!row.enabled } : { ...DEFAULTS };
}

/** Points a bill earns: `base` is the pre-tax amount after discounts. */
function pointsFor(base, s) {
  if (!(base > 0) || !(s.earn_per_amount > 0)) return 0;
  return Math.floor((base * s.earn_points) / s.earn_per_amount);
}

/**
 * How many points can actually be redeemed: never more than the balance, the
 * room left on the bill, or the owner's max % of the bill; below the minimum
 * redeem it is 0. Clamped (never rejected) so an offline sale always goes through.
 */
function clampRedeem({ requested, balance, headroom, subtotal }, s) {
  const pv = Number(s.point_value);
  if (!s.enabled || !(pv > 0)) return 0;
  const cap = Math.min(headroom, (subtotal * Number(s.max_redeem_pct)) / 100);
  const pts = Math.min(Math.floor(requested) || 0, Math.max(balance, 0), Math.floor(cap / pv));
  return pts > 0 && pts >= s.min_redeem_points ? pts : 0;
}

/**
 * Inside the bill transaction, before the bill is inserted. Locks the
 * customer's ledger so two devices cannot spend the same points.
 * Returns { customerId, points, value } — points 0 when nothing applies.
 */
async function planRedeem(tx, businessId, phone, requested, { subtotal, headroom }) {
  const none = { customerId: null, points: 0, value: 0 };
  if (!(requested > 0)) return none; // the common case: no queries, no work
  const p = canonicalPhone(phone);
  if (!p) return none;
  const s = await getSettings(businessId, tx);
  if (!s.enabled) return none;
  const r = await tx.request()
    .input('business_id', sql.UniqueIdentifier, businessId)
    .input('phone', sql.NVarChar(20), p)
    .query(`
      SELECT c.id,
             (SELECT ISNULL(SUM(points), 0) FROM loyalty_ledger WITH (UPDLOCK, HOLDLOCK)
              WHERE customer_id = c.id) AS balance
      FROM customers c WHERE c.business_id = @business_id AND c.phone = @phone`);
  const row = r.recordset[0];
  if (!row) return none;
  const points = clampRedeem({ requested, balance: row.balance, headroom, subtotal }, s);
  return { customerId: row.id, points, value: Math.round(points * Number(s.point_value) * 100) / 100 };
}

/** After the bill row exists, in the same transaction. */
async function recordRedeem(tx, businessId, billId, plan) {
  if (!plan.points) return;
  await tx.request()
    .input('business_id', sql.UniqueIdentifier, businessId)
    .input('customer_id', sql.UniqueIdentifier, plan.customerId)
    .input('bill_id', sql.UniqueIdentifier, billId)
    .input('points', sql.Int, -plan.points)
    .query(`INSERT INTO loyalty_ledger (business_id, customer_id, bill_id, kind, points)
            VALUES (@business_id, @customer_id, @bill_id, 'redeem', @points)`);
}

// Look back this far at most, so a sweep never scans a business's whole history.
const SWEEP_DAYS = 60;

/**
 * Credit paid bills and reverse voided ones. Fire and forget: never rejects.
 * Customers must already exist (customers.js upserts them after each bill);
 * a bill whose customer is not there yet is picked up by the next sweep.
 */
function sweep(businessId) {
  return (async () => {
    const s = await getSettings(businessId);
    if (!s.enabled) return;
    const since = new Date(Math.max(
      new Date(s.enabled_at || 0).getTime(), Date.now() - SWEEP_DAYS * 864e5));
    const req = () => pool.request()
      .input('business_id', sql.UniqueIdentifier, businessId)
      .input('since', sql.DateTime2, since);
    const t0 = (await pool.request().query('SELECT GETUTCDATE() AS t')).recordset[0].t;
    await req()
      .input('ep', sql.Int, s.earn_points)
      .input('epa', sql.Decimal(10, 2), s.earn_per_amount)
      .query(`
        INSERT INTO loyalty_ledger (business_id, customer_id, bill_id, kind, points)
        SELECT b.business_id, c.id, b.id, 'earn',
               FLOOR((b.subtotal - b.discount_amount) * @ep / @epa)
        FROM bills b
        JOIN customers c ON c.business_id = b.business_id
                        AND c.phone = dbo.canonical_phone(b.customer_phone)
        WHERE b.business_id = @business_id AND b.status = 'finalized'
          AND b.payment_status = 'paid' AND b.customer_phone IS NOT NULL
          AND COALESCE(b.finalized_at, b.created_at) >= @since
          AND FLOOR((b.subtotal - b.discount_amount) * @ep / @epa) > 0
          AND NOT EXISTS (SELECT 1 FROM loyalty_ledger l WHERE l.bill_id = b.id AND l.kind = 'earn')`);
    await req().query(`
      INSERT INTO loyalty_ledger (business_id, customer_id, bill_id, kind, points)
      SELECT l.business_id, l.customer_id, l.bill_id, 'void_' + l.kind, -l.points
      FROM loyalty_ledger l JOIN bills b ON b.id = l.bill_id
      WHERE l.business_id = @business_id AND b.status = 'voided'
        AND l.kind IN ('earn', 'redeem')
        AND NOT EXISTS (SELECT 1 FROM loyalty_ledger v
                        WHERE v.bill_id = l.bill_id AND v.kind = 'void_' + l.kind)`);
    await notifyEarned(businessId, t0);
  })().catch((err) => logger.warn({ err, businessId }, 'loyalty sweep failed (bill unaffected)'));
}

/**
 * WhatsApp "you earned N points, balance M" for the bills this sweep just
 * credited. Skipped entirely when WHATSAPP_TPL_POINTS is unset or the owner's
 * "points message" switch (engagement_settings.points_msg_on) is off. Only bills
 * finalized in the last 24h, so turning loyalty on never messages old bills;
 * the (customer, kind, bill) dedupe row makes a repeat sweep send nothing.
 * Opted-out customers are never messaged.
 */
async function notifyEarned(businessId, t0) {
  if (!process.env.WHATSAPP_TPL_POINTS) return;
  const r = await pool.request()
    .input('b', sql.UniqueIdentifier, businessId)
    .input('t0', sql.DateTime2, t0).query(`
      SELECT l.bill_id, l.points, c.id AS customer_id, c.phone,
             (SELECT ISNULL(SUM(points), 0) FROM loyalty_ledger WHERE customer_id = c.id) AS balance,
             (SELECT name FROM businesses WHERE id = @b) AS shop
      FROM loyalty_ledger l
      JOIN customers c ON c.id = l.customer_id
      JOIN bills b ON b.id = l.bill_id
      WHERE l.business_id = @b AND l.kind = 'earn' AND l.points > 0 AND l.created_at >= @t0
        AND c.opted_out = 0
        AND EXISTS (SELECT 1 FROM engagement_settings e WHERE e.business_id = @b AND e.points_msg_on = 1)
        AND COALESCE(b.finalized_at, b.created_at) >= DATEADD(hour, -24, GETUTCDATE())`);
  const { sendPointsMessage } = require('./whatsapp');
  for (const row of r.recordset) {
    let id;
    try {
      const ins = await pool.request()
        .input('b', sql.UniqueIdentifier, businessId)
        .input('cid', sql.UniqueIdentifier, row.customer_id)
        .input('phone', sql.NVarChar(20), row.phone)
        .input('key', sql.NVarChar(100), String(row.bill_id))
        .query(`INSERT INTO campaign_messages (business_id, customer_id, phone, status, kind, dedupe_key)
                OUTPUT INSERTED.id VALUES (@b, @cid, @phone, 'queued', 'points', @key)`);
      id = ins.recordset[0].id;
    } catch (err) {
      if (err.number === 2601 || err.number === 2627) continue; // already messaged for this bill
      throw err;
    }
    const out = await sendPointsMessage({
      phone: row.phone, shopName: row.shop || '', earned: row.points, balance: row.balance });
    await pool.request()
      .input('id', sql.UniqueIdentifier, id)
      .input('status', sql.NVarChar(20), out.sent ? 'sent' : out.skipped ? 'skipped' : 'failed')
      .input('err', sql.NVarChar(500), out.error ? String(out.error).slice(0, 500) : null)
      .query('UPDATE campaign_messages SET status = @status, error_detail = @err WHERE id = @id');
  }
}

async function balanceOf(customerId) {
  await poolConnect;
  const r = await pool.request()
    .input('id', sql.UniqueIdentifier, customerId)
    .query('SELECT ISNULL(SUM(points), 0) AS balance FROM loyalty_ledger WHERE customer_id = @id');
  return r.recordset[0].balance;
}

module.exports = { DEFAULTS, getSettings, pointsFor, clampRedeem, planRedeem, recordRedeem, sweep, balanceOf };
