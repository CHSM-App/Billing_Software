// =============================================================================
// offers.js — birthday / anniversary / regular discount vouchers (migration 092).
//
// The engine creates them with the message. At billing the app asks which ones
// a phone number has (findFor), puts the discount into the bill's normal
// discount field, and sends offer_id; markUsed then stamps the voucher with the
// bill so it works once. The server does not recompute the discount: the
// cashier can already type any discount, so the voucher only guards against
// reuse. A voided bill frees its voucher (read-time check, nothing to undo).
// =============================================================================

const { pool, poolConnect, sql } = require('./db');
const { canonicalPhone } = require('./customers');
const { istDay } = require('./engagement');

const USABLE = `o.expires_at >= @today AND (o.used_bill_id IS NULL
  OR EXISTS (SELECT 1 FROM bills v WHERE v.id = o.used_bill_id AND v.status = 'voided'))`;

/** Offers this phone number can use today. */
async function findFor(businessId, phone, now = new Date()) {
  const p = canonicalPhone(phone);
  if (!p) return [];
  await poolConnect;
  const r = await pool.request()
    .input('b', sql.UniqueIdentifier, businessId)
    .input('phone', sql.NVarChar(20), p)
    .input('today', sql.Date, istDay(now))
    .query(`SELECT o.id, o.kind, o.type, o.value, o.max_amount, o.expires_at
            FROM customer_offers o JOIN customers c ON c.id = o.customer_id
            WHERE o.business_id = @b AND c.phone = @phone AND ${USABLE}
            ORDER BY o.expires_at`);
  return r.recordset;
}

/**
 * Stamp the offer with the bill. `runner` is the bill's transaction (or the
 * pool). Never throws on a bad / used / expired offer — a sale is never
 * rejected over a voucher — and returns whether it was applied.
 */
async function markUsed(runner, businessId, billId, offerId, phone, now = new Date()) {
  const p = canonicalPhone(phone);
  if (!offerId || !p) return false;
  const r = await runner.request()
    .input('b', sql.UniqueIdentifier, businessId)
    .input('id', sql.UniqueIdentifier, offerId)
    .input('bill', sql.UniqueIdentifier, billId)
    .input('phone', sql.NVarChar(20), p)
    .input('today', sql.Date, istDay(now))
    .query(`UPDATE o SET used_bill_id = @bill
            FROM customer_offers o JOIN customers c ON c.id = o.customer_id
            WHERE o.id = @id AND o.business_id = @b AND c.phone = @phone AND ${USABLE}`);
  return r.rowsAffected[0] > 0;
}

/** "10% off" / "₹100 off" (+ cap). Pure. */
function describe(type, value, maxAmount) {
  const base = type === 'flat' ? `₹${value} off` : `${value}% off`;
  return type === 'percent' && maxAmount > 0 ? `${base} (up to ₹${maxAmount})` : base;
}

module.exports = { findFor, markUsed, describe };
