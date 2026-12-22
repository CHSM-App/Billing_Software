// Customer-facing bill number formatting.
//
// Bills are stored as '<prefix>-<seq>' ('INV-0007', or 'INV-a7f4-0001' for
// bills numbered offline on a device). Customers only see the part after the
// prefix — on the WhatsApp message and the public receipt page — while the
// full bill_number stays the identifier inside the app and the database.

const crypto = require('crypto');
const sql = require('mssql');

/**
 * Strips the leading letter prefix and its dash: 'INV-0007' → '0007',
 * 'INV-a7f4-0001' → 'a7f4-0001'. Numbers without such a prefix are returned
 * unchanged.
 * @param {string} billNumber
 * @returns {string}
 */
function stripBillPrefix(billNumber) {
  return String(billNumber ?? '').replace(/^[A-Za-z]+-/, '');
}

// The highest '<prefix>-<digits>' in use, into @bn_prefix / @bn_max. Offline
// numbers ('INV-a7f4-0001') carry a second dash, so they're not counted — a
// COUNT(*) over all bills used to skip one online number per synced offline
// bill. Concurrent bills are serialized on the business row, not the bills:
// locking bill rows would block (or deadlock with) a finalize/void that
// already holds one. The MAX is a separate statement so it reads after the
// lock is granted — which only holds inside a transaction.
// From FY 2027-28 each financial year (IST, from 1 April) is its own series
// restarting at 0001: the FY's start year joins the prefix, 'INV-27-0001'
// (GST wants numbers unique per FY). Earlier bills keep 'INV-0001' — the
// extra dash keeps the two formats out of each other's MAX.
// ponytail: MAX scans the business's bills (index seek on business_id); add a
// counter column if that ever gets slow.
const BILL_SEQ_SQL = `
  DECLARE @bn_prefix NVARCHAR(20), @bn_max INT;
  SELECT @bn_prefix = ISNULL(NULLIF(LTRIM(RTRIM(bill_prefix)), ''), 'INV')
  FROM businesses WITH (UPDLOCK, ROWLOCK) WHERE id = @business_id;
  SET @bn_prefix = ISNULL(@bn_prefix, 'INV');
  DECLARE @bn_today DATE = CAST(DATEADD(MINUTE, 330, SYSUTCDATETIME()) AS DATE);
  DECLARE @bn_fy INT = YEAR(@bn_today) - CASE WHEN MONTH(@bn_today) < 4 THEN 1 ELSE 0 END;
  IF @bn_fy >= 2027 SET @bn_prefix = @bn_prefix + '-' + RIGHT(CAST(@bn_fy AS VARCHAR(4)), 2);
  SELECT @bn_max = ISNULL(MAX(TRY_CAST(SUBSTRING(bill_number, LEN(@bn_prefix) + 2, 50) AS INT)), 0)
  FROM bills
  WHERE business_id = @business_id
    AND bill_number LIKE @bn_prefix + '-%'
    AND SUBSTRING(bill_number, LEN(@bn_prefix) + 2, 50) NOT LIKE '%[^0-9]%';`;

/**
 * Next server bill number: highest existing '<prefix>-<digits>' + 1.
 * @returns {Promise<string>}
 */
async function nextBillNumber(transaction, businessId) {
  const result = await transaction.request()
    .input('business_id', sql.UniqueIdentifier, businessId)
    .query(`${BILL_SEQ_SQL}
      SELECT @bn_max AS cnt, @bn_prefix AS bill_prefix;`);
  const row = result.recordset[0] || {};
  const prefix = (row.bill_prefix || 'INV').trim() || 'INV';
  return `${prefix}-` + String((row.cnt || 0) + 1).padStart(4, '0');
}

/**
 * A draft (held / open order) is not a bill yet, so it takes no number from
 * the sequence: a held bill settled after four others would otherwise carry
 * an older number than theirs, and a voided one would leave a gap. It holds
 * this placeholder until NUMBER_DRAFT_SQL gives it the next real number. The
 * inner dash keeps it out of the MAX above whatever the business prefix is.
 * @returns {string} e.g. 'DRAFT-3fa9c01b-2e4d'
 */
function draftBillNumber() {
  return 'DRAFT-' + crypto.randomUUID().slice(0, 13);
}

/**
 * A held order's short Order no. (Order #12): what the kitchen, the QR page and
 * Open Orders call it while it has no bill number. Starts again at 1 each
 * business day — the same day as BUSINESS_DATE_SQL (stockLedger.js): IST,
 * shifted by the business's day_end_hour. Locked on the business row like the
 * bill number, inside the caller's transaction.
 * @returns {Promise<number>}
 */
async function nextOrderNo(transaction, businessId) {
  const result = await transaction.request()
    .input('business_id', sql.UniqueIdentifier, businessId)
    .query(`
      DECLARE @od_shift INT;
      SELECT @od_shift = 330 - 60 * ISNULL(day_end_hour, 0)
      FROM businesses WITH (UPDLOCK, ROWLOCK) WHERE id = @business_id;
      SET @od_shift = ISNULL(@od_shift, 330);
      DECLARE @od_start DATETIME2 = DATEADD(MINUTE, -@od_shift,
        CAST(CAST(DATEADD(MINUTE, @od_shift, SYSUTCDATETIME()) AS DATE) AS DATETIME2));
      SELECT ISNULL(MAX(order_no), 0) + 1 AS order_no
      FROM bills WHERE business_id = @business_id AND created_at >= @od_start;
    `);
  return Number((result.recordset[0] || {}).order_no) || 1;
}

// Prepended to the statement that settles a draft (or hands it over printed):
// a draft still on its placeholder takes the next number. Needs @id and
// @business_id, and must run inside a transaction (see BILL_SEQ_SQL). NOCOUNT
// keeps it out of the caller's rowsAffected.
const NUMBER_DRAFT_SQL = `
  SET NOCOUNT ON;
  IF EXISTS (SELECT 1 FROM bills WHERE id = @id AND business_id = @business_id
               AND status = 'draft' AND bill_number LIKE 'DRAFT-%')
  BEGIN
    ${BILL_SEQ_SQL}
    UPDATE bills SET bill_number = @bn_prefix + '-' + FORMAT(@bn_max + 1, '0000')
    WHERE id = @id AND business_id = @business_id;
  END
  SET NOCOUNT OFF;`;

module.exports = { stripBillPrefix, nextBillNumber, draftBillNumber, nextOrderNo, NUMBER_DRAFT_SQL };
