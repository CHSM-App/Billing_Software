// Customer-facing bill number formatting.
//
// Bills are stored as '<prefix>-<seq>' ('INV-0007', or 'INV-a7f4-0001' for
// bills numbered offline on a device). Customers only see the part after the
// prefix — on the WhatsApp message and the public receipt page — while the
// full bill_number stays the identifier inside the app and the database.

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

/**
 * Next server bill number: highest existing '<prefix>-<digits>' + 1. Offline
 * numbers ('INV-a7f4-0001') carry a second dash, so they're not counted — a
 * COUNT(*) over all bills used to skip one online number per synced offline bill.
 * Concurrent bills are serialized on the business row, not the bills: locking
 * bill rows would block (or deadlock with) a finalize/void that already holds
 * one. The MAX is a separate statement so it reads after the lock is granted.
 * ponytail: MAX scans the business's bills (index seek on business_id); add a
 * counter column if that ever gets slow.
 * @returns {Promise<string>}
 */
async function nextBillNumber(transaction, businessId) {
  const result = await transaction.request()
    .input('business_id', sql.UniqueIdentifier, businessId)
    .query(`
      DECLARE @prefix NVARCHAR(10);
      SELECT @prefix = ISNULL(NULLIF(LTRIM(RTRIM(bill_prefix)), ''), 'INV')
      FROM businesses WITH (UPDLOCK, ROWLOCK) WHERE id = @business_id;
      SET @prefix = ISNULL(@prefix, 'INV');
      SELECT ISNULL(MAX(TRY_CAST(SUBSTRING(bill_number, LEN(@prefix) + 2, 50) AS INT)), 0) AS cnt,
             @prefix AS bill_prefix
      FROM bills
      WHERE business_id = @business_id
        AND bill_number LIKE @prefix + '-%'
        AND SUBSTRING(bill_number, LEN(@prefix) + 2, 50) NOT LIKE '%[^0-9]%';
    `);
  const row = result.recordset[0] || {};
  const prefix = (row.bill_prefix || 'INV').trim() || 'INV';
  return `${prefix}-` + String((row.cnt || 0) + 1).padStart(4, '0');
}

module.exports = { stripBillPrefix, nextBillNumber };
