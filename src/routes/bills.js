const express = require('express');
const { pool, poolConnect, sql } = require('../db');
const { requireAuth } = require('../auth');
const { whatsappLimiter } = require('../middleware/rateLimiter');
const logger = require('../logger');
const audit = require('../audit');
const { isValidDateString, todayUtc, dayRange, dateRange, addMonths } = require('../dateUtils');
const { sendBillLink, normalisePhone, sendReceiptLink, logWhatsappSend } = require('../whatsapp');
const { generateReceiptToken, RECEIPT_BASE } = require('../receiptToken');
const { sendLowStockNotification, sendBillVoidedNotification } = require('../fcm');
const { broadcast } = require('../realtime');
const batches = require('../batches');
const { computeRoundOff, netUnitPrice } = require('../money');
const { BILL_ITEMS_JOIN, BILL_ITEMS_ORDER } = require('../billItemsOrder');
const { validateExtraData, isIndianMobile } = require('../validate');
const { logMovement, REDATE_SALE_SQL, snapshotBillCosts } = require('../stockLedger');
const { issueKot } = require('../kots');

// "Retail & Warranty" shops: a finalized bill line sold against a
// warranty-eligible item becomes a warranty record automatically (manual
// entries are also possible — see routes/warranties.js). Never awaited by a
// caller and never throws past this function — same resilience pattern as
// upsertCustomer (../customers.js): a warranty row is a convenience, not
// something that may ever block or fail a sale.
async function autoCreateWarranties(businessId, billId, userId) {
  try {
    await poolConnect;
    const result = await pool.request()
      .input('business_id', sql.UniqueIdentifier, businessId)
      .input('bill_id', sql.UniqueIdentifier, billId)
      .query(`
        SELECT bi.id AS bill_item_id, bi.item_id, bi.item_name, i.category, i.default_warranty_months,
               b.customer_name, b.customer_phone, b.warranty_extra_data,
               CAST(ISNULL(b.finalized_at, b.created_at) AS DATE) AS purchase_date
        FROM bill_items bi
        JOIN bills b ON b.id = bi.bill_id
        JOIN items i ON i.id = bi.item_id
        JOIN businesses bz ON bz.id = b.business_id
        WHERE bi.bill_id = @bill_id AND b.business_id = @business_id
          -- Shop switched warranty tracking off (Settings): items keep their
          -- flag for when it comes back on, but no new records are made.
          AND bz.warranty_enabled = 1
          -- Restaurants don't track warranties (the app hides the option).
          AND bz.business_type NOT IN ('restaurant_with_tables', 'restaurant_no_tables')
          AND i.warranty_eligible = 1
          AND NOT EXISTS (SELECT 1 FROM warranties w WHERE w.bill_item_id = bi.id)
      `);

    for (const row of result.recordset) {
      // Nothing to look the warranty up by later — skip rather than create an
      // orphaned record staff could never find again.
      if (!row.customer_phone) continue;
      const months = row.default_warranty_months || 12;
      const expiry = addMonths(row.purchase_date, months);

      await pool.request()
        .input('business_id', sql.UniqueIdentifier, businessId)
        .input('customer_name', sql.NVarChar(200), row.customer_name || null)
        .input('customer_phone', sql.NVarChar(20), row.customer_phone)
        .input('item_id', sql.UniqueIdentifier, row.item_id)
        .input('item_name', sql.NVarChar(200), row.item_name)
        .input('category', sql.NVarChar(100), row.category || null)
        .input('bill_id', sql.UniqueIdentifier, billId)
        .input('bill_item_id', sql.UniqueIdentifier, row.bill_item_id)
        .input('purchase_date', sql.Date, row.purchase_date)
        .input('warranty_months', sql.Int, months)
        .input('expiry_date', sql.Date, expiry)
        // Captured at billing time (migration 065), e.g. a tyre's vehicle KM
        // reading — copied verbatim, same JSON text, onto every warranty row
        // this bill creates. Null when nothing was entered.
        .input('extra_data', sql.NVarChar(sql.MAX), row.warranty_extra_data || null)
        .input('created_by_user_id', sql.UniqueIdentifier, userId)
        .query(`
          INSERT INTO warranties (business_id, customer_name, customer_phone, item_id, item_name,
            category, bill_id, bill_item_id, purchase_date, warranty_months, expiry_date, extra_data, created_by_user_id)
          VALUES (@business_id, @customer_name, @customer_phone, @item_id, @item_name,
            @category, @bill_id, @bill_item_id, @purchase_date, @warranty_months, @expiry_date, @extra_data, @created_by_user_id)
        `);
    }
  } catch (err) {
    logger.warn({ err, bill_id: billId }, 'auto-create warranty failed');
  }
}

// Shared by create and finalize so a mode accepted when a bill is parked is
// still accepted when it is settled. 'split' = paid in several parts, listed
// in bill_payments (migration 050).
const validPaymentModes = ['cash', 'upi', 'card', 'credit', 'other', 'split'];

// The tenders one part of a split bill can be — any mode but 'split' itself.
// A 'credit' part is what the customer still owes (bills.credit_amount).
const SPLIT_MODES = ['cash', 'upi', 'card', 'other', 'credit'];

// A split bill's `payments`: 2–5 parts, each mode at most once, amounts > 0.
// Only the caller knows the bill's payable, so the sum is checked there.
function parsePayments(payments) {
  if (!Array.isArray(payments) || payments.length < 2 || payments.length > SPLIT_MODES.length) {
    return { error: `A split bill needs 2 to ${SPLIT_MODES.length} payments` };
  }
  const rows = [];
  for (const p of payments) {
    const mode = p && p.mode;
    const amount = Number(p && p.amount);
    if (!SPLIT_MODES.includes(mode)) {
      return { error: `payment mode must be one of: ${SPLIT_MODES.join(', ')}` };
    }
    if (rows.some((r) => r.mode === mode)) {
      return { error: `Payment mode "${mode}" is listed twice` };
    }
    if (!Number.isFinite(amount) || amount <= 0) {
      return { error: 'Each payment amount must be greater than 0' };
    }
    rows.push({ mode, amount: Math.round(amount * 100) / 100 });
  }
  const credit = rows.find((r) => r.mode === 'credit');
  return {
    rows,
    sum: Math.round(rows.reduce((s, r) => s + r.amount, 0) * 100) / 100,
    creditAmount: credit ? credit.amount : null,
  };
}

// The figure the parts must add up to: the bill's Net Payable.
// The sale time an offline bill carries (finalized_at), when believable: not
// in the future beyond clock skew, not older than an offline queue could hold.
// Anything else falls back to server time (null) rather than rejecting — a 400
// would park an already-printed sale in the conflict screen.
const SALE_TIME_SKEW_MS = 5 * 60 * 1000;
const SALE_TIME_MAX_AGE_MS = 90 * 24 * 60 * 60 * 1000;
function clientSaleTime(value, now = Date.now(), maxAgeMs = SALE_TIME_MAX_AGE_MS) {
  if (value === undefined || value === null) return null;
  const t = typeof value === 'string' ? Date.parse(value) : NaN;
  if (Number.isFinite(t) && t <= now + SALE_TIME_SKEW_MS && t >= now - maxAgeMs) {
    return new Date(t);
  }
  logger.warn({ finalized_at: value }, 'ignoring implausible client finalized_at');
  return null;
}

function payableOf(total, discount, roundOff) {
  return Math.round((Number(total) - Number(discount || 0) + Number(roundOff || 0)) * 100) / 100;
}

// The app adds its parts up against the payable IT computed; the server
// re-prices the bill, and the two can differ by a paisa or so of rounding.
// Up to ₹0.10 the last part absorbs the gap, so the stored parts always add up
// to exactly the bill (and reports to exactly total sales). More than that is
// a real mismatch. Returns an error message, or null after fitting `split`.
const SPLIT_SLACK = 0.10;
function fitSplit(split, payable) {
  const gap = Math.round((payable - split.sum) * 100) / 100;
  if (gap === 0) return null;
  const last = split.rows[split.rows.length - 1];
  if (Math.abs(gap) > SPLIT_SLACK || last.amount + gap <= 0) {
    return `Payments add up to ₹${split.sum.toFixed(2)} but the bill is ₹${payable.toFixed(2)}`;
  }
  last.amount = Math.round((last.amount + gap) * 100) / 100;
  split.sum = payable;
  if (last.mode === 'credit') split.creditAmount = last.amount;
  return null;
}

async function insertPayments(request, billId, rows) {
  request.input('bill_id', sql.UniqueIdentifier, billId);
  const values = rows.map((r, i) => {
    request
      .input(`pay_mode${i}`, sql.NVarChar(20), r.mode)
      .input(`pay_amount${i}`, sql.Decimal(10, 2), r.amount);
    return `(@bill_id, @pay_mode${i}, @pay_amount${i})`;
  });
  await request.query(`INSERT INTO bill_payments (bill_id, mode, amount) VALUES ${values.join(', ')}`);
}

// Gives every split bill in `bills` its `payments` list, in one query. Bills
// paid in a single mode have no rows and are left as they were.
async function attachPayments(bills) {
  const split = bills.filter((b) => b.payment_mode === 'split');
  if (split.length === 0) return bills;
  const req = pool.request();
  const names = split.map((b, i) => {
    req.input(`pb${i}`, sql.UniqueIdentifier, b.id);
    return `@pb${i}`;
  });
  const result = await req.query(`
    SELECT bill_id, mode, amount FROM bill_payments
    WHERE bill_id IN (${names.join(',')})
    ORDER BY created_at, mode
  `);
  const byBill = {};
  for (const r of result.recordset) {
    (byBill[String(r.bill_id).toLowerCase()] ||= []).push({ mode: r.mode, amount: Number(r.amount) });
  }
  for (const b of split) b.payments = byBill[String(b.id).toLowerCase()] || [];
  return bills;
}
const { stripBillPrefix, nextBillNumber, draftBillNumber, nextOrderNo, NUMBER_DRAFT_SQL } = require('../billNumber');
const { parseAdditionalCharges, serializeCharges, attachCharges } = require('../charges');
const {
  round2, parseCollections, checkCollections, pourIntoModes, recordCreditPayments,
  reverseCollections, attachCreditInfo, DUE,
} = require('../creditPayments');
const { upsertCustomer, syncCustomers, canonicalPhone, billPhoneMatch } = require('../customers');
const loyalty = require('../loyalty');
const offers = require('../offers');

const router = express.Router();

// Customer address / GSTIN (migration 061): trimmed, capped, blank = NULL.
// No format check on the GSTIN — the app validates it, and a queued offline
// bill must never fail to sync over a typo.
function customerText(v, max, upper = false) {
  const t = typeof v === 'string' ? v.trim() : '';
  return t ? (upper ? t.toUpperCase() : t).slice(0, max) : null;
}

// B2B / B2C flag (migration 086). Anything else is stored as NULL ("not
// flagged") rather than refused, for the same reason as above.
function supplyType(v) {
  const t = typeof v === 'string' ? v.trim().toUpperCase() : '';
  return t === 'B2B' || t === 'B2C' ? t : null;
}

// Re-derive a bill's round_off from its (already persisted) total & discount so
// the final payable stays reconciled after a totals-changing edit. When rounding
// is disabled for the business it is forced to 0. ROUND(x, 0) in SQL Server is
// round-half-up for the non-negative payable (total - discount), matching the
// create path's computeRoundOff. subtotal/tax/discount/total are never touched.
async function recomputeRoundOff(transaction, billId, roundOffEnabled) {
  await transaction.request()
    .input('id', sql.UniqueIdentifier, billId)
    .input('enabled', sql.Bit, roundOffEnabled ? 1 : 0)
    .query(`
      UPDATE bills
      SET round_off = CASE
        WHEN @enabled = 1
        THEN ROUND(total - discount_amount, 0) - (total - discount_amount)
        ELSE 0
      END
      WHERE id = @id
    `);
}

// Pay after print: an edited draft no longer matches the bill that was handed
// over, so it goes back to "not printed" and its table from 'billed' back to
// 'occupied' — staff print it again. With [payableBefore], only when the
// payable (total − discount + round-off) moved off it. Returns the freed
// table's id (for the 'tables' broadcast), or null when nothing changed.
async function clearPrinted(transaction, billId, businessId, payableBefore = null) {
  const r = await transaction.request()
    .input('id', sql.UniqueIdentifier, billId)
    .input('business_id', sql.UniqueIdentifier, businessId)
    .input('before', sql.Decimal(12, 2), payableBefore)
    .query(`
      DECLARE @t TABLE (table_id UNIQUEIDENTIFIER NULL);
      UPDATE bills SET printed_at = NULL
      OUTPUT INSERTED.table_id INTO @t
      WHERE id = @id AND business_id = @business_id AND printed_at IS NOT NULL
        AND (@before IS NULL OR total - discount_amount + round_off <> @before);
      UPDATE tables SET status = 'occupied'
      WHERE business_id = @business_id AND status = 'billed'
        AND id IN (SELECT table_id FROM @t);
      SELECT table_id FROM @t;
    `);
  return r.recordset[0] ? r.recordset[0].table_id || null : null;
}

// Build a parameterized IN clause for an array of UUIDs.
// Returns { clause: '@p0,@p1,...', bind: (request) => request }
// Usage: const { clause, bind } = inParams(ids); bind(request); ... WHERE id IN (${clause})
function inParams(ids, type) {
  const sqlType = type || sql.UniqueIdentifier;
  const names = ids.map((_, i) => `@p${i}`);
  const bind = (request) => {
    ids.forEach((id, i) => request.input(`p${i}`, sqlType, id));
    return request;
  };
  return { clause: names.join(','), bind };
}

// Finalizing a bill (and collecting payment) is reserved for cashiers and
// owners. A 'server' takes/builds orders as drafts and sends them to the
// kitchen, but cannot finalize or take payment.
function cashierOrOwner(req, res, next) {
  if (req.user.role !== 'cashier' && req.user.role !== 'owner') {
    return res.status(403).json({ error: 'Only a cashier or owner can finalize a bill or take payment' });
  }
  next();
}

// Largest quantity one staff line may carry. Far above any real sale (a
// wholesale 5000 kg line fits) and well inside Decimal(10,2).
const STAFF_MAX_LINE_QTY = 99999;

// Every line's quantity must be a positive, sane number. Without this a
// negative line lowered the bill total and ADDED stock (stock - (-qty) passes
// the `stock >= @qty` guard), and NaN reached the database. There is no
// returns flow that sends negatives. Returns an error message, or null.
function badQuantity(items) {
  const bad = items.find((i) => {
    const qty = Number(i && i.quantity);
    return !Number.isFinite(qty) || qty <= 0 || qty > STAFF_MAX_LINE_QTY;
  });
  return bad ? `Each item needs a quantity between 0 and ${STAFF_MAX_LINE_QTY}` : null;
}

// Load the variants referenced by a set of request line items, scoped to the
// business (via the parent item). Returns a map keyed by variant id. Line items
// without a variant_id are ignored. Runs inside the caller's transaction so the
// rows are locked consistently with the stock updates that follow.
async function loadVariantMap(transaction, businessId, items) {
  const variantIds = [...new Set(items.map((i) => i.variant_id).filter(Boolean))];
  if (variantIds.length === 0) return {};
  const { clause, bind } = inParams(variantIds);
  const result = await bind(transaction.request())
    .input('business_id', sql.UniqueIdentifier, businessId)
    .query(`
      SELECT v.id, v.item_id, v.label, v.price, v.stock_quantity, v.low_stock_threshold
      FROM item_variants v
      JOIN items i ON i.id = v.item_id
      WHERE v.id IN (${clause}) AND i.business_id = @business_id AND v.is_active = 1
    `);
  const map = {};
  for (const row of result.recordset) map[row.id] = row;
  return map;
}

// Reject any line that bills a variant item WITHOUT choosing a size.
//
// A variant item's base `items.price` is a placeholder — the real prices live on
// its sizes (Chicken 65: base 230, but half 180 / Full 280). A line with no
// variant_id would silently bill that placeholder, charging the customer a price
// that isn't on the menu. The clients open a size picker, but a scanned
// item-level barcode used to skip it, so this is enforced server-side where
// every path (online, offline sync, QR ordering) must pass.
//
// Returns an error string when a line is invalid, or null when all lines are OK.
async function findMissingVariantError(transaction, businessId, items) {
  const noVariantIds = [
    ...new Set(items.filter((i) => !i.variant_id).map((i) => i.item_id).filter(Boolean)),
  ];
  if (noVariantIds.length === 0) return null;
  const { clause, bind } = inParams(noVariantIds);
  const result = await bind(transaction.request())
    .input('business_id', sql.UniqueIdentifier, businessId)
    .query(`
      SELECT DISTINCT i.name
      FROM item_variants v
      JOIN items i ON i.id = v.item_id
      WHERE v.item_id IN (${clause}) AND i.business_id = @business_id AND v.is_active = 1
    `);
  if (result.recordset.length === 0) return null;
  const names = result.recordset.map((r) => r.name).join(', ');
  return `Select a size for: ${names}`;
}

// Resolve the price to charge for one line: the variant's own price when it has
// one, otherwise the parent item's.
//
// items.price is nullable for an item sold only through its sizes, so both can
// legitimately be null — and `parseFloat(null)` is NaN, which would propagate
// silently through subtotal/tax/total and store a corrupt bill. Returning null
// here lets the caller reject the line instead.
function resolveUnitPrice(dbItem, variant) {
  if (variant && variant.price != null) return parseFloat(variant.price);
  if (dbItem.price != null) return parseFloat(dbItem.price);
  return null;
}

// Resolve one line's net (pre-tax) unit price and tax rate from the item's
// stored price, honouring items.price_inclusive_tax.
//
// An exclusive-priced item quotes the net rate directly and tax is added on top.
// An inclusive-priced (MRP) item quotes the GROSS rate, so the net rate is
// back-calculated: net = gross / (1 + rate/100). Billing then proceeds
// identically for both — bill_items.unit_price always holds the NET rate, so
// subtotal, discount-on-net, tax_amount, round-off and the printed tax invoice
// need no special cases, and an inclusive line still totals to its MRP.
//
// Rounding is deliberately left to the caller's existing line/bill rounding: we
// return full precision here so qty x net + tax lands on the MRP rather than
// drifting a paisa per unit.
//
// When GST is off (or the item carries no rate) there is no tax to extract, so
// an inclusive price IS the net price and both branches agree.
function resolveNetPriceAndRate(dbItem, variant, gstEnabled) {
  const grossOrNet = resolveUnitPrice(dbItem, variant);
  const taxRate = gstEnabled && dbItem.tax_rate != null ? parseFloat(dbItem.tax_rate) : null;
  if (grossOrNet == null) return { unitPrice: null, taxRate };
  const inclusive = dbItem.price_inclusive_tax === true || dbItem.price_inclusive_tax === 1;
  return { unitPrice: netUnitPrice(grossOrNet, taxRate, inclusive), taxRate };
}

// Per-line price edit / discount from the order card. `price_override` is the
// NET pre-discount rate and `discount_amount` the ₹ off the line's net, both
// optional. The stored unit_price is the DISCOUNTED net rate, so every
// taxable = qty × unit_price query (reports, GST summary, receipts) follows the
// edit with no change; discount_amount is kept alongside for display.
//
// `access` (repriceAccess) decides whose values stand:
//   'full'  — the request's. The owner always; a cashier while the owner lets
//             staff edit prices (businesses.staff_can_edit_price, migration 076).
//   'lists' — a cashier the owner has locked. The request's price stands only
//             where it is one of the owner's price-list prices or what the line
//             already `carried` (an owner's edit on a held bill); its discount
//             only where it is the carried one. Anything else bills at catalog.
//   'none'  — anyone else gets `carried` — a draft's existing values
//             (update-items) — in place of the request's, so a waiter neither
//             changes nor wipes the cashier's edits.
const canReprice = (user) => user.role === 'owner' || user.role === 'cashier';
function repriceAccess(user, staffCanEditPrice) {
  if (user.role === 'owner') return 'full';
  if (user.role !== 'cashier') return 'none';
  return staffCanEditPrice ? 'full' : 'lists';
}

// The business's active price lists, read only for a locked cashier ('lists'):
// each list's adjust_pct and its fixed prices keyed by recipeKey(item, size).
async function loadPriceLists(transaction, businessId) {
  const r = await transaction.request()
    .input('business_id', sql.UniqueIdentifier, businessId)
    .query(`
      SELECT pl.id, pl.adjust_pct, pli.item_id, pli.variant_id, pli.price
      FROM price_lists pl
      LEFT JOIN price_list_items pli ON pli.price_list_id = pl.id
      WHERE pl.business_id = @business_id AND pl.is_active = 1
    `);
  const byId = new Map();
  for (const row of r.recordset) {
    let list = byId.get(row.id);
    if (!list) {
      list = { adjustPct: row.adjust_pct == null ? null : parseFloat(row.adjust_pct), fixed: {} };
      byId.set(row.id, list);
    }
    if (row.item_id) list.fixed[recipeKey(row.item_id, row.variant_id)] = parseFloat(row.price);
  }
  return [...byId.values()];
}

// The NET rates [lists] bill this line at: a list's fixed price, else the
// catalog price moved by its adjust_pct (to paise) — PriceList.priceFor in the
// app's models.dart. A size never borrows its item's fixed price.
function listNetsFor(lists, dbItem, variant, taxRate) {
  if (!lists) return [];
  const inclusive = dbItem.price_inclusive_tax === true || dbItem.price_inclusive_tax === 1;
  const base = resolveUnitPrice(dbItem, variant);
  const nets = [];
  for (const list of lists) {
    let gross = list.fixed[recipeKey(dbItem.id, variant ? variant.id : null)];
    if (gross == null && base != null && list.adjustPct) {
      gross = parseFloat((base * (1 + list.adjustPct / 100)).toFixed(2));
    }
    if (gross != null) nets.push(netUnitPrice(gross, taxRate, inclusive));
  }
  return nets;
}

const near = (a, b) => Math.abs(a - b) < 0.01;

// The price list a bill was opened with (migration 059). Pricing never reads it
// — list prices arrive as each line's price_override — it only lets a held bill
// reopen on the same list. Same gate as price_override: a waiter's value is
// ignored, so their edits never clear the cashier's list. Returns
// { set: false } (leave the column alone), { set: true, id } or { error }.
async function resolvePriceList(req) {
  if (!Object.prototype.hasOwnProperty.call(req.body, 'price_list_id') ||
      !canReprice(req.user)) {
    return { set: false };
  }
  const id = req.body.price_list_id;
  if (id === null || id === '') return { set: true, id: null };
  if (typeof id !== 'string' ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)) {
    return { error: 'price_list_id must be a valid UUID' };
  }
  const found = await pool.request()
    .input('id', sql.UniqueIdentifier, id)
    .input('business_id', sql.UniqueIdentifier, req.user.business_id)
    .query('SELECT id FROM price_lists WHERE id = @id AND business_id = @business_id');
  if (found.recordset.length === 0) return { error: 'Price list not found' };
  return { set: true, id };
}
function applyLineOverrides(i, resolvedNet, qty, access, carried, listNets = []) {
  let src = carried || {};
  if (access === 'full') {
    src = i;
  } else if (access === 'lists') {
    const p = parseFloat(i.price_override);
    const d = parseFloat(i.discount_amount);
    const priorP = parseFloat(src.price_override);
    const priorD = parseFloat(src.discount_amount);
    src = {
      price_override: listNets.some((n) => near(n, p)) || near(priorP, p) ? p : undefined,
      discount_amount: near(priorD, d) ? d : undefined,
    };
  }
  const p = parseFloat(src.price_override);
  const net = Number.isFinite(p) && p >= 0 ? p : resolvedNet;
  const d = parseFloat(src.discount_amount);
  const discount = Number.isFinite(d) && d > 0
    ? parseFloat(Math.min(d, qty * net).toFixed(2))
    : 0;
  return { unitPrice: qty > 0 ? (qty * net - discount) / qty : net, discount };
}

// Thrown when a line has no price on either the variant or its parent item —
// data that should be unreachable (a sized item's variants all carry prices),
// but billing NaN would be far worse than a clear 400.
class PricelessLineError extends Error {
  constructor(itemName) {
    super(`No price set for: ${itemName}`);
    this.itemName = itemName;
  }
}

// Key a recipe lookup by the line it belongs to.
//
// An item WITHOUT sizes keeps its recipe on the item itself (variant_id NULL);
// an item WITH sizes carries one per size. A line therefore matches exactly one
// set of rows and there is no merging: a sized line NEVER falls back to the
// item-level rows, mirroring the price rule (a sized item's own price is
// meaningless — see migration 031).
const recipeKey = (itemId, variantId) => `${itemId}|${variantId || ''}`;

// Load recipe rows for a set of line items, keyed by (item_id, variant_id). Each
// entry is a list of { raw_material_id, quantity, stock_quantity, low_stock_threshold, name }.
// Rows are read inside the transaction so raw-material stock is consistent with
// the deductions that follow.
async function loadRecipeMap(transaction, businessId, items) {
  const itemIds = [...new Set(items.map((i) => i.item_id).filter(Boolean))];
  if (itemIds.length === 0) return {};
  const { clause, bind } = inParams(itemIds);
  // Fetching by item pulls every size's rows for that item — a few extra rows,
  // but it keeps the predicate simple and avoids a composite IN whose NULL
  // matching is easy to get wrong.
  const result = await bind(transaction.request())
    .input('business_id', sql.UniqueIdentifier, businessId)
    .query(`
      SELECT ir.item_id, ir.variant_id, ir.raw_material_id, ir.quantity,
             rm.name, rm.stock_quantity, rm.low_stock_threshold
      FROM item_recipes ir
      JOIN raw_materials rm ON rm.id = ir.raw_material_id
      JOIN items i ON i.id = ir.item_id
      WHERE ir.item_id IN (${clause}) AND i.business_id = @business_id
        AND rm.business_id = @business_id AND rm.is_active = 1
    `);
  const map = {};
  for (const row of result.recordset) {
    const k = recipeKey(row.item_id, row.variant_id);
    (map[k] = map[k] || []).push(row);
  }
  return map;
}

/** A line's preferred stock batch, if it names a well-formed one. Anything
 *  else means "oldest first" — a bad pick never fails a sale (batches.js). */
const preferredBatch = (v) => (typeof v === 'string'
  && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v) ? v : null);

// Atomically decrement stock for one line item. When the line references a
// variant, the variant's stock is the target; otherwise the item's. Returns
// true if a row was updated (or stock is untracked/NULL), false on shortfall.
// `ctx` = { billId, at } feeds the stock ledger (see stockLedger.js).
async function decrementLineStock(transaction, businessId, li, itemMap, variantMap, ctx = {}) {
  const ok = await decrementLineStockRow(transaction, businessId, li, itemMap, variantMap);
  const tracked = li.variant_id
    ? variantMap[li.variant_id]?.stock_quantity != null
    : itemMap[li.item_id].stock_quantity != null;
  if (ok && tracked) {
    await logMovement(transaction, {
      businessId, itemId: li.item_id, variantId: li.variant_id,
      qty: -li.quantity, type: 'sale', refId: ctx.billId, at: ctx.at,
    });
  }
  return ok;
}

async function decrementLineStockRow(transaction, businessId, li, itemMap, variantMap) {
  if (li.variant_id) {
    const variant = variantMap[li.variant_id];
    if (!variant || variant.stock_quantity == null) return true; // untracked
    const r = await transaction.request()
      .input('variant_id', sql.UniqueIdentifier, li.variant_id)
      .input('qty', sql.Decimal(10, 2), li.quantity)
      .query(`
        UPDATE item_variants
        SET stock_quantity = stock_quantity - @qty
        WHERE id = @variant_id AND stock_quantity >= @qty
      `);
    return r.rowsAffected[0] > 0;
  }
  if (itemMap[li.item_id].stock_quantity == null) return true; // untracked
  const r = await transaction.request()
    .input('item_id', sql.UniqueIdentifier, li.item_id)
    .input('business_id', sql.UniqueIdentifier, businessId)
    .input('qty', sql.Decimal(10, 2), li.quantity)
    .query(`
      UPDATE items
      SET stock_quantity = stock_quantity - @qty
      WHERE id = @item_id AND business_id = @business_id AND stock_quantity >= @qty
    `);
  return r.rowsAffected[0] > 0;
}

// Build the list of stock shortfalls for a set of line items, aggregating
// requested amounts per stock target so multiple lines hitting the same target
// are summed. Covers all three line kinds plus recipe raw materials. Returns an
// array of { item_name, requested, available, ... } — empty when everything fits.
// This is an early check; the atomic guarded UPDATEs remain the true gate.
function checkInsufficientStock(lineItems, itemMap, variantMap, recipeMap) {
  // Requested amount per target key; available amount per target key.
  const requested = {};   // key -> amount
  const available = {};    // key -> amount (null = untracked)
  const label = {};        // key -> display name for the error

  const setAvail = (key, val, name) => {
    if (!(key in available)) { available[key] = val; label[key] = name; }
  };

  for (const li of lineItems) {
    if (li.variant_id) {
      const key = `var:${li.variant_id}`;
      const v = variantMap[li.variant_id];
      setAvail(key, v ? v.stock_quantity : null, li.item_name);
      requested[key] = (requested[key] || 0) + parseFloat(li.quantity);
    } else {
      const key = `item:${li.item_id}`;
      setAvail(key, itemMap[li.item_id]?.stock_quantity ?? null, li.item_name);
      requested[key] = (requested[key] || 0) + parseFloat(li.quantity);
    }

    // Recipe raw materials consumed by this line's item — or, when the line
    // names a size, by that size specifically.
    const rows = recipeMap[recipeKey(li.item_id, li.variant_id)] || [];
    for (const r of rows) {
      const key = `rm:${r.raw_material_id}`;
      setAvail(key, r.stock_quantity, r.name);
      requested[key] = (requested[key] || 0) + parseFloat(r.quantity) * parseFloat(li.quantity);
    }
  }

  const out = [];
  for (const key of Object.keys(requested)) {
    const avail = available[key];
    if (avail != null && requested[key] > parseFloat(avail)) {
      out.push({ item_name: label[key], requested: requested[key], available: parseFloat(avail) });
    }
  }
  return out;
}

// Deduct every raw-material line in this line's recipe. `recipeMap` is keyed by
// recipeKey(item_id, variant_id) -> [{ raw_material_id, quantity, stock_quantity }].
// Returns true when all raw materials had enough stock (or were untracked),
// false on any shortfall.
async function decrementRecipe(transaction, li, recipeMap) {
  const rows = recipeMap[recipeKey(li.item_id, li.variant_id)];
  if (!rows || rows.length === 0) return true;
  for (const r of rows) {
    if (r.stock_quantity == null) continue; // untracked raw material
    const used = parseFloat(r.quantity) * parseFloat(li.quantity);
    const upd = await transaction.request()
      .input('id', sql.UniqueIdentifier, r.raw_material_id)
      // Decimal(12,4), matching item_recipes.quantity (widened by migration 020
      // for exactly this reason). At (10,2) a 0.005 kg pinch truncated to 0.00
      // and deducted nothing — and restoreLineStock must round identically or
      // every void would leak stock.
      .input('qty', sql.Decimal(12, 4), used)
      .query(`
        UPDATE raw_materials
        SET stock_quantity = stock_quantity - @qty
        WHERE id = @id AND stock_quantity >= @qty
      `);
    if (upd.rowsAffected[0] === 0) return false;
  }
  return true;
}

// Restore stock for a line item (used when voiding/replacing bill items).
// Mirrors decrementLineStock: variants restore the variant count, plain lines
// the item count. Also restores any recipe raw materials consumed by the line.
async function restoreLineStock(transaction, businessId, li, ctx = {}) {
  let r = null;
  if (li.variant_id) {
    r = await transaction.request()
      .input('variant_id', sql.UniqueIdentifier, li.variant_id)
      .input('qty', sql.Decimal(10, 2), li.quantity)
      .query('UPDATE item_variants SET stock_quantity = stock_quantity + @qty WHERE id = @variant_id AND stock_quantity IS NOT NULL');
  } else if (li.item_id) {
    r = await transaction.request()
      .input('item_id', sql.UniqueIdentifier, li.item_id)
      .input('business_id', sql.UniqueIdentifier, businessId)
      .input('qty', sql.Decimal(10, 2), li.quantity)
      .query('UPDATE items SET stock_quantity = stock_quantity + @qty WHERE id = @item_id AND business_id = @business_id AND stock_quantity IS NOT NULL');
  }
  if (r && r.rowsAffected[0] > 0) {
    // 'void' = bill cancelled; 'sale' = a draft's old lines handed back on edit.
    await logMovement(transaction, {
      businessId, itemId: li.item_id, variantId: li.variant_id,
      qty: Number(li.quantity), type: ctx.type || 'void', refId: ctx.billId,
    });
  }

  // Restore recipe raw materials, if this line consumes any.
  //
  // The variant predicate is essential. This is a set-based UPDATE that
  // re-derives quantities straight from the table rather than from the
  // preloaded map, so without it a void would restore the item-level rows AND
  // every size's rows at once — silently crediting stock several times over.
  // `= @variant_id` alone would never match NULL, hence the explicit IS NULL arm.
  if (li.item_id) {
    await transaction.request()
      .input('item_id', sql.UniqueIdentifier, li.item_id)
      .input('variant_id', sql.UniqueIdentifier, li.variant_id || null)
      // Must match decrementRecipe's binding exactly, or a void returns a
      // different amount than the sale removed.
      .input('qty', sql.Decimal(12, 4), li.quantity)
      .query(`
        UPDATE rm
        SET rm.stock_quantity = rm.stock_quantity + (ir.quantity * @qty)
        FROM raw_materials rm
        JOIN item_recipes ir ON ir.raw_material_id = rm.id
        WHERE ir.item_id = @item_id
          AND ((@variant_id IS NULL AND ir.variant_id IS NULL)
               OR ir.variant_id = @variant_id)
          AND rm.stock_quantity IS NOT NULL
      `);
  }
}

// Build the low-stock notification list: which stock targets crossed from
// above-threshold to at/below-threshold on this bill. Variant lines use the
// variant's own stock/threshold; plain lines use the item's. `requested` is the
// per-target aggregated quantity (keyed by variant id when present, else item id).
function collectLowStock(lineItems, itemMap, variantMap, requested) {
  const lowItems = [];
  const seen = new Set();
  for (const li of lineItems) {
    const isVariant = !!li.variant_id;
    const key = li.variant_id || li.item_id;
    if (!key || seen.has(key)) continue;
    seen.add(key);

    const src = isVariant ? variantMap[li.variant_id] : itemMap[li.item_id];
    if (!src || src.stock_quantity == null || src.low_stock_threshold == null) continue;

    const stockBefore = parseFloat(src.stock_quantity);
    const threshold   = parseFloat(src.low_stock_threshold);
    const stockAfter  = stockBefore - (requested[key] || 0);
    if (stockBefore > threshold && stockAfter <= threshold) {
      // Variant rows carry the "Name (Label)" snapshot on li.item_name.
      lowItems.push({ name: li.item_name, remaining: stockAfter });
    }
  }
  return lowItems;
}

// Generate bill number: INV-0001, INV-0002, ...
// Fetch full bill with line items
async function fetchBill(billId, businessId) {
  const billResult = await pool.request()
    .input('id', sql.UniqueIdentifier, billId)
    .input('business_id', sql.UniqueIdentifier, businessId)
    .query(`
      SELECT b.id, b.business_id, b.bill_number, b.order_no, b.table_id, b.customer_name, b.customer_phone,
             b.customer_address, b.customer_gstin,
             b.subtotal, b.tax_amount, b.discount_amount, b.charges_amount, b.additional_charges,
             b.warranty_extra_data,
             b.total, b.round_off, b.payment_mode, b.status, b.price_list_id,
             b.printed_at, b.supply_type, b.void_reason,
             b.payment_status, b.settled_at, b.settled_payment_mode, b.credit_amount,
             b.credit_collected,
             b.created_by_user_id, b.created_at, b.finalized_at, b.receipt_token,
             -- "Billed by": who settled it, else (older bills, drafts) who
             -- started it.
             COALESCE(fu.name, cu.name) AS billed_by,
             t.table_number,
             -- Payment the CUSTOMER already made online, for a bill that began
             -- life as an online-store order. Joined rather than copied onto
             -- the bill: online_orders is where it is recorded, and a join also
             -- surfaces it for orders accepted before this shipped.
             o.order_number AS online_order_number,
             o.fulfilment   AS online_fulfilment,
             o.address      AS online_address,
             o.paid_amount  AS online_paid_amount,
             o.payment_txn_id AS online_payment_txn_id,
             o.payment_status AS online_payment_status
      FROM bills b
      LEFT JOIN tables t ON t.id = b.table_id
      LEFT JOIN online_orders o ON o.bill_id = b.id
      LEFT JOIN users fu ON fu.id = b.finalized_by_user_id
      LEFT JOIN users cu ON cu.id = b.created_by_user_id
      WHERE b.id = @id AND b.business_id = @business_id
    `);

  if (billResult.recordset.length === 0) return null;
  const bill = attachCharges(billResult.recordset[0]);

  const itemsResult = await pool.request()
    .input('bill_id', sql.UniqueIdentifier, billId)
    .query(`
      SELECT bi.id, bi.bill_id, bi.item_id, bi.variant_id, bi.item_name, bi.quantity, bi.unit_price, bi.tax_rate, bi.hsn_code, bi.line_total, bi.discount_amount, bi.batch_id,
             bi.kitchen_status, bi.kitchen_done_at,
             -- What this bill already holds from each batch (a reopened held
             -- bill adds it back when the cart works out its cost).
             (SELECT a.batch_id, SUM(a.quantity) AS qty
              FROM stock_batch_allocations a
              WHERE a.bill_id = bi.bill_id AND a.item_id = bi.item_id
                AND ((bi.variant_id IS NULL AND a.variant_id IS NULL) OR a.variant_id = bi.variant_id)
              GROUP BY a.batch_id
              FOR JSON PATH) AS held_batches
      FROM bill_items bi
      ${BILL_ITEMS_JOIN}
      WHERE bi.bill_id = @bill_id
      ${BILL_ITEMS_ORDER}
    `);

  bill.items = itemsResult.recordset;
  await attachPayments([bill]);
  // Old dues it collected; or, for a credit bill, what has been paid on it.
  await attachCreditInfo([bill]);
  return bill;
}

// POST /api/bills
router.post('/', requireAuth, async (req, res) => {
  const { items, table_id, customer_name, customer_phone, customer_address, customer_gstin, customer_birthday, customer_anniversary, supply_type, payment_mode, status, client_bill_id, discount_amount, bill_number, round_off, additional_charges, payments, finalized_at, warranty_extra_data, quotation_id, redeem_points, offer_id, send_kot } = req.body;

  if (!items || !Array.isArray(items) || items.length === 0) {
    return res.status(400).json({ error: 'items array is required and must not be empty' });
  }
  const qtyError = badQuantity(items);
  if (qtyError) return res.status(400).json({ error: qtyError });
  if (!payment_mode) {
    return res.status(400).json({ error: 'payment_mode is required' });
  }
  if (!validPaymentModes.includes(payment_mode)) {
    return res.status(400).json({ error: `payment_mode must be one of: ${validPaymentModes.join(', ')}` });
  }
  const billStatus = status || 'finalized';
  if (!['draft', 'finalized'].includes(billStatus)) {
    return res.status(400).json({ error: 'status must be draft or finalized' });
  }
  // A server may only open/build orders (drafts); finalizing + taking payment is
  // reserved for cashiers and owners.
  if (billStatus === 'finalized' && req.user.role === 'server') {
    return res.status(403).json({ error: 'A server can only send orders to the kitchen; a cashier finalizes the bill and takes payment' });
  }
  // Split: the parts are chosen when the bill is settled, so only a finalized
  // bill (the offline queue posts those directly) may carry them.
  let split = null;
  if (payment_mode === 'split') {
    if (billStatus !== 'finalized') {
      return res.status(400).json({ error: 'A split payment is chosen when the bill is settled, not on a draft' });
    }
    split = parsePayments(payments);
    if (split.error) return res.status(400).json({ error: split.error });
  }
  // Credit (udhaari): the sale is finalized but unpaid — money is collected
  // later via the Credit tab. We must know *who* owes, so name + phone are
  // mandatory. A draft is never "on credit" (it's just an open order). A split
  // with a credit part is unpaid for that part (credit_amount) the same way.
  const isCredit = billStatus === 'finalized' &&
    (payment_mode === 'credit' || !!(split && split.creditAmount));
  if (isCredit) {
    if (!customer_name || !customer_name.trim() || !customer_phone || !customer_phone.trim()) {
      return res.status(400).json({ error: 'Customer name and phone are required for a credit bill' });
    }
  }
  // Unpaid only for credit sales; everything else is paid at creation.
  const paymentStatus = isCredit ? 'unpaid' : 'paid';
  // client_bill_id must be a UUID v4 when supplied
  if (client_bill_id !== undefined && (typeof client_bill_id !== 'string' || !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(client_bill_id))) {
    return res.status(400).json({ error: 'client_bill_id must be a valid UUID' });
  }
  // quotation_id: this bill converts that quotation (routes/quotations.js) —
  // marked converted inside the same transaction below.
  if (quotation_id !== undefined && quotation_id !== null && (typeof quotation_id !== 'string' || !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(quotation_id))) {
    return res.status(400).json({ error: 'quotation_id must be a valid UUID' });
  }
  // bill_number, when supplied (offline sync), preserves the number already
  // printed on the customer's receipt. Constrain it to a safe invoice-number
  // shape and length so it can't inject arbitrary data.
  if (bill_number !== undefined && bill_number !== null &&
      (typeof bill_number !== 'string' || !/^[A-Za-z0-9\-/]{1,50}$/.test(bill_number))) {
    return res.status(400).json({ error: 'bill_number must be alphanumeric (with - or /), up to 50 chars' });
  }
  // round_off, when supplied (offline sync), preserves the exact adjustment
  // already printed on the customer's receipt. Must be a small signed number
  // (a single-rupee rounding is always within [-1, 1)).
  if (round_off !== undefined && round_off !== null &&
      (typeof round_off !== 'number' || !Number.isFinite(round_off) ||
       round_off <= -1 || round_off >= 1)) {
    return res.status(400).json({ error: 'round_off must be a number in (-1, 1)' });
  }
  // Additional charges (delivery, packaging, ...): [{ name, amount }]. Folded
  // into total below; never taxed, never reduced by the discount.
  const parsedCharges = parseAdditionalCharges(additional_charges);
  if (parsedCharges.error) {
    return res.status(400).json({ error: parsedCharges.error });
  }
  const { charges: chargeList, chargesAmount } = parsedCharges;
  // Warranty details captured at billing time (migration 065) — e.g. a
  // tyre's vehicle KM reading — copied verbatim into every warranty record
  // autoCreateWarranties creates for this bill, and printed on the receipt
  // (gated on the owner's Billing Setup toggle). Optional: never blocks the
  // sale, unlike the customer-phone requirement.
  const warrantyExtraDataInvalid = validateExtraData(warranty_extra_data);
  if (warrantyExtraDataInvalid) {
    return res.status(400).json({ error: warrantyExtraDataInvalid });
  }
  // Offline sync sends when the sale actually happened; without it the bill
  // would be dated when the device came back online.
  const saleTime = billStatus === 'finalized' ? clientSaleTime(finalized_at) : null;

  try {
    await poolConnect;

    // ── Idempotency gate ──────────────────────────────────────────────────────
    // If the client supplied a client_bill_id and we already have a bill with
    // that id for this business, the request is a duplicate (e.g. network
    // timeout followed by a retry).  Return the existing bill instead of
    // creating a second one.  HTTP 200 (not 201) signals "already existed".
    if (client_bill_id) {
      const existing = await pool.request()
        .input('business_id',    sql.UniqueIdentifier, req.user.business_id)
        .input('client_bill_id', sql.NVarChar(36),     client_bill_id)
        .query(`
          SELECT id FROM bills
          WHERE business_id = @business_id AND client_bill_id = @client_bill_id
        `);
      if (existing.recordset.length > 0) {
        const bill = await fetchBill(existing.recordset[0].id, req.user.business_id);
        logger.info({ client_bill_id, bill_id: bill.id }, 'duplicate bill submission — returning existing');
        return res.status(200).json(bill);
      }
    }
    // ─────────────────────────────────────────────────────────────────────────

    const priceList = await resolvePriceList(req);
    if (priceList.error) return res.status(400).json({ error: priceList.error });

    const transaction = pool.transaction();
    await transaction.begin();

    try {
      // Read inventory flag and item data inside the transaction so they are
      // consistent with the stock update that follows (no TOCTOU gap).
      const bizResult = await transaction.request()
        .input('business_id', sql.UniqueIdentifier, req.user.business_id)
        .query('SELECT inventory_enabled, round_off_enabled, gst_enabled, staff_can_edit_price, batch_tracking_enabled FROM businesses WHERE id = @business_id');
      const inventoryEnabled = bizResult.recordset[0]?.inventory_enabled;
      const batchesOn = !!inventoryEnabled && !!bizResult.recordset[0]?.batch_tracking_enabled;
      const roundOffEnabled = !!bizResult.recordset[0]?.round_off_enabled;
      // When GST is disabled for the business, tax is ignored entirely — even if
      // an item still carries a leftover tax_rate from when GST was on. Every
      // line's tax becomes 0 and no tax_amount accrues.
      const gstEnabled = !!bizResult.recordset[0]?.gst_enabled;
      // Price / discount edits — see applyLineOverrides. A locked cashier gives
      // no bill discount either.
      const access = repriceAccess(req.user, bizResult.recordset[0]?.staff_can_edit_price !== false);
      const priceLists = access === 'lists'
        ? await loadPriceLists(transaction, req.user.business_id) : null;

      const { clause: itemClause, bind: bindItems } = inParams(items.map((i) => i.item_id));
      const itemsData = await bindItems(transaction.request())
        .input('business_id', sql.UniqueIdentifier, req.user.business_id)
        .query(`
          SELECT id, name, price, tax_rate, price_inclusive_tax, hsn_code, stock_quantity, low_stock_threshold
          FROM items
          WHERE id IN (${itemClause}) AND business_id = @business_id AND is_active = 1
        `);
      const itemMap = {};
      for (const row of itemsData.recordset) itemMap[row.id] = row;

      // Validate all items exist
      const missingItems = items.filter((i) => !itemMap[i.item_id]);
      if (missingItems.length > 0) {
        await transaction.rollback();
        return res.status(400).json({ error: `Item not found: ${missingItems[0].item_id}` });
      }

      // Load referenced variants (sizes) and validate they belong to their item.
      const variantMap = await loadVariantMap(transaction, req.user.business_id, items);
      const badVariant = items.find(
        (i) => i.variant_id && (!variantMap[i.variant_id] || variantMap[i.variant_id].item_id !== i.item_id),
      );
      if (badVariant) {
        await transaction.rollback();
        return res.status(400).json({ error: `Variant not found: ${badVariant.variant_id}` });
      }

      // A variant item must be billed with a size — never at its base price.
      const missingVariant = await findMissingVariantError(
        transaction, req.user.business_id, items);
      if (missingVariant) {
        await transaction.rollback();
        return res.status(400).json({ error: missingVariant });
      }

      // Recipe rows (raw materials) for any items that consume them.
      const recipeMap = await loadRecipeMap(transaction, req.user.business_id, items);

      // Calculate totals
      let subtotal = 0;
      let taxAmount = 0;
      const lineItems = items.map((i) => {
        const dbItem = itemMap[i.item_id];
        const variant = i.variant_id ? variantMap[i.variant_id] : null;
        const qty = parseFloat(i.quantity);
        // Variant price overrides item price when set; otherwise fall back.
        // GST off → tax ignored entirely (rate treated as null, line tax 0).
        // Inclusive-priced items are converted to their net rate here.
        const { unitPrice: catalogNet, taxRate } = resolveNetPriceAndRate(dbItem, variant, gstEnabled);
        if (catalogNet == null) throw new PricelessLineError(dbItem.name);
        const { unitPrice, discount } = applyLineOverrides(
          i, catalogNet, qty, access, null,
          listNetsFor(priceLists, dbItem, variant, taxRate));
        const itemName = variant ? `${dbItem.name} (${variant.label})` : dbItem.name;
        const lineTax = taxRate ? qty * unitPrice * (taxRate / 100) : 0;
        const lineTotal = qty * unitPrice + lineTax;
        subtotal += qty * unitPrice;
        taxAmount += lineTax;
        return {
          item_id: dbItem.id,
          variant_id: variant ? variant.id : null,
          item_name: itemName,
          quantity: qty,
          unit_price: unitPrice,
          tax_rate: taxRate,
          hsn_code: dbItem.hsn_code || null,
          line_total: parseFloat(lineTotal.toFixed(2)),
          discount_amount: discount,
          // The cashier's batch pick (batches.js); NULL = oldest first.
          batch_id: preferredBatch(i.batch_id),
        };
      });
      subtotal = parseFloat(subtotal.toFixed(2));
      taxAmount = parseFloat(taxAmount.toFixed(2));
      // Discount applies to the NET (pre-tax) subtotal; tax is then charged on
      // the discounted net. So clamp the discount to the subtotal and scale the
      // tax in proportion (bill-level: tax × discountedNet / subtotal). total is
      // subtotal + the discounted tax, so payable (total − discount) equals
      // discountedNet + discountedTax — the identity round-off/payable rely on.
      const manualDiscount = access === 'lists' ? 0 : parseFloat(Math.min(
        Math.max(parseFloat(discount_amount) || 0, 0),
        subtotal,
      ).toFixed(2));
      // Loyalty points the customer spends (clamped to their balance and the
      // owner's rules — never rejects the sale). Applied as extra discount so
      // totals, tax and reports need no special case.
      const redeemPlan = billStatus === 'finalized' && access !== 'lists'
        ? await loyalty.planRedeem(transaction, req.user.business_id, customer_phone,
            parseInt(redeem_points, 10) || 0, { subtotal, headroom: subtotal - manualDiscount })
        : { customerId: null, points: 0, value: 0 };
      const discountAmount = parseFloat((manualDiscount + redeemPlan.value).toFixed(2));
      if (subtotal > 0 && discountAmount > 0) {
        taxAmount = parseFloat(
          (taxAmount * (subtotal - discountAmount) / subtotal).toFixed(2));
      }
      // Additional charges sit on top of the taxed items: they are part of the
      // total (so payable = total − discount + round_off still holds) but are
      // outside the taxable base and untouched by the discount.
      const total = parseFloat((subtotal + taxAmount + chargesAmount).toFixed(2));

      // Invoice-level round-off. subtotal/tax/discount/total above are NEVER
      // modified; round_off is a separate signed adjustment on the final payable
      // (total - discount). Offline bills carry the exact round_off already
      // printed on the customer's receipt — preserve it verbatim; online bills
      // compute it server-side from the business's round_off_enabled setting.
      const roundOff = (round_off !== undefined && round_off !== null)
        ? parseFloat(Number(round_off).toFixed(2))
        : computeRoundOff(total - discountAmount, roundOffEnabled);

      // The parts of a split bill must add up to exactly what it charges.
      const mismatch = split && fitSplit(split, payableOf(total, discountAmount, roundOff));
      if (mismatch) {
        await transaction.rollback();
        return res.status(400).json({ error: mismatch });
      }

      // Centralized stock pre-check: validate ALL items before any writes.
      // itemMap rows were fetched inside this transaction (locked), so
      // stock_quantity here reflects the committed state at transaction start.
      // The atomic UPDATE below is still the final concurrency guard, but this
      // pre-check catches obvious shortfalls early and reports all failing items
      // at once rather than discovering them one-by-one mid-write.
      // Aggregate requested quantities per item — used for both stock validation
      // and the post-commit low-stock notification check below.
      // Aggregate requested quantities per stock target. The target is the
      // variant when present, otherwise the item — so a size's stock is checked
      // independently of the base item and its other sizes.
      // Per-target requested totals for the low-stock notification below.
      const stockKey = (li) => li.variant_id || li.item_id;
      const requested = {};
      for (const li of lineItems) {
        requested[stockKey(li)] = (requested[stockKey(li)] || 0) + li.quantity;
      }

      if (inventoryEnabled) {
        const insufficient = checkInsufficientStock(lineItems, itemMap, variantMap, recipeMap);
        if (insufficient.length > 0) {
          await transaction.rollback();
          return res.status(409).json({
            error: 'Insufficient stock',
            items: insufficient,
          });
        }
      }

      // Offline bills carry the number already printed on the customer's
      // receipt (bill_number) — keep it verbatim. Only bills created directly on
      // the server (no client number) get a fresh server sequence — a draft
      // only once it is settled (see draftBillNumber).
      const billNumber = (bill_number && bill_number.trim())
        ? bill_number.trim()
        : billStatus === 'draft'
          ? draftBillNumber()
          : await nextBillNumber(transaction, req.user.business_id);
      const orderNo = billStatus === 'draft'
        ? await nextOrderNo(transaction, req.user.business_id)
        : null;
      const receiptToken = generateReceiptToken();

      // Insert bill
      const billResult = await transaction.request()
        .input('business_id',     sql.UniqueIdentifier, req.user.business_id)
        .input('bill_number',     sql.NVarChar(50),     billNumber)
        .input('order_no',        sql.Int,              orderNo)
        .input('table_id',        sql.UniqueIdentifier, table_id || null)
        .input('customer_name',   sql.NVarChar(200),    customer_name || null)
        .input('customer_phone',  sql.NVarChar(20),     customer_phone || null)
        .input('customer_address', sql.NVarChar(500),   customerText(customer_address, 500))
        .input('customer_gstin',  sql.NVarChar(15),     customerText(customer_gstin, 15, true))
        .input('supply_type',     sql.NVarChar(3),      supplyType(supply_type))
        .input('subtotal',        sql.Decimal(10, 2),   subtotal)
        .input('tax_amount',      sql.Decimal(10, 2),   taxAmount)
        .input('discount_amount', sql.Decimal(10, 2),   discountAmount)
        .input('charges_amount',  sql.Decimal(10, 2),   chargesAmount)
        .input('additional_charges', sql.NVarChar(sql.MAX), serializeCharges(chargeList))
        .input('warranty_extra_data', sql.NVarChar(sql.MAX),
          Array.isArray(warranty_extra_data) && warranty_extra_data.length > 0
            ? JSON.stringify(warranty_extra_data) : null)
        .input('total',           sql.Decimal(10, 2),   total)
        .input('round_off',       sql.Decimal(10, 2),   roundOff)
        .input('payment_mode',    sql.NVarChar(20),     payment_mode)
        .input('payment_status',  sql.NVarChar(20),     paymentStatus)
        .input('credit_amount',   sql.Decimal(10, 2),   split ? split.creditAmount : null)
        .input('status',          sql.NVarChar(20),     billStatus)
        .input('created_by_user_id', sql.UniqueIdentifier, req.user.user_id)
        .input('client_bill_id',  sql.NVarChar(36),     client_bill_id || null)
        .input('receipt_token',   sql.NVarChar(16),     receiptToken)
        .input('sale_time',       sql.DateTime2,        saleTime)
        .input('price_list_id',   sql.UniqueIdentifier, priceList.set ? priceList.id : null)
        // An offline sale was ordered and finalized in one moment, so its
        // client time is both dates. A draft gets finalized_at on finalize.
        .query(`
          INSERT INTO bills (business_id, bill_number, order_no, table_id, customer_name, customer_phone,
                             customer_address, customer_gstin, supply_type,
                             subtotal, tax_amount, discount_amount, charges_amount, additional_charges,
                             warranty_extra_data,
                             total, round_off, payment_mode, payment_status, credit_amount, status,
                             created_by_user_id, client_bill_id, receipt_token, price_list_id,
                             created_at, finalized_at, finalized_by_user_id)
          OUTPUT INSERTED.id
          VALUES (@business_id, @bill_number, @order_no, @table_id, @customer_name, @customer_phone,
                  @customer_address, @customer_gstin, @supply_type,
                  @subtotal, @tax_amount, @discount_amount, @charges_amount, @additional_charges,
                  @warranty_extra_data,
                  @total, @round_off, @payment_mode, @payment_status, @credit_amount, @status,
                  @created_by_user_id, @client_bill_id, @receipt_token, @price_list_id,
                  COALESCE(@sale_time, SYSUTCDATETIME()),
                  CASE WHEN @status = 'finalized' THEN COALESCE(@sale_time, SYSUTCDATETIME()) END,
                  -- Settled in one step: the creator is also the biller.
                  CASE WHEN @status = 'finalized' THEN @created_by_user_id END)
        `);

      const billId = billResult.recordset[0].id;
      await loyalty.recordRedeem(transaction, req.user.business_id, billId, redeemPlan);
      if (billStatus === 'finalized') await offers.markUsed(transaction, req.user.business_id, billId, offer_id, customer_phone);

      if (split) await insertPayments(transaction.request(), billId, split.rows);

      // Converting a quotation: it closes with this bill or not at all, so a
      // second device converting the same quote gets a 409, not a twin bill.
      if (quotation_id) {
        const conv = await transaction.request()
          .input('quotation_id', sql.UniqueIdentifier, quotation_id)
          .input('business_id', sql.UniqueIdentifier, req.user.business_id)
          .input('bill_id', sql.UniqueIdentifier, billId)
          .query(`
            UPDATE quotations
            SET status = 'converted', bill_id = @bill_id, converted_at = SYSUTCDATETIME()
            WHERE id = @quotation_id AND business_id = @business_id AND status = 'open'
          `);
        if (!conv.rowsAffected[0]) {
          await transaction.rollback();
          return res.status(409).json({ error: 'Quotation already converted' });
        }
      }

      // Insert bill_items — one multi-row INSERT instead of one network round
      // trip per line (a 15-item bill was 15 sequential awaits in series; this
      // is exactly one, whatever the cart size, which is most of why settling
      // a bill with several lines felt slow). Unconditional insert with no
      // per-row pass/fail to track, so batching it is risk-free — unlike the
      // guarded stock/recipe decrements below, which stay one-at-a-time
      // because each needs its own success check to name the short item.
      if (lineItems.length > 0) {
        const insertReq = transaction.request()
          .input('bill_id', sql.UniqueIdentifier, billId);
        const rows = lineItems.map((li, i) => {
          insertReq
            .input(`item_id${i}`, sql.UniqueIdentifier, li.item_id)
            .input(`variant_id${i}`, sql.UniqueIdentifier, li.variant_id || null)
            .input(`item_name${i}`, sql.NVarChar(200), li.item_name)
            .input(`quantity${i}`, sql.Decimal(10, 2), li.quantity)
            .input(`unit_price${i}`, sql.Decimal(12, 4), li.unit_price)
            .input(`tax_rate${i}`, sql.Decimal(5, 2), li.tax_rate)
            .input(`hsn_code${i}`, sql.NVarChar(10), li.hsn_code || null)
            .input(`discount_amount${i}`, sql.Decimal(10, 2), li.discount_amount || 0)
            .input(`batch_id${i}`, sql.UniqueIdentifier, li.batch_id || null)
            .input(`line_total${i}`, sql.Decimal(10, 2), li.line_total);
          return `(@bill_id, @item_id${i}, @variant_id${i}, @item_name${i}, @quantity${i}, @unit_price${i}, @tax_rate${i}, @hsn_code${i}, @line_total${i}, @discount_amount${i}, @batch_id${i})`;
        });
        await insertReq.query(`
          INSERT INTO bill_items (bill_id, item_id, variant_id, item_name, quantity, unit_price, tax_rate, hsn_code, line_total, discount_amount, batch_id)
          VALUES ${rows.join(', ')}
        `);
      }

      // Update table status if table_id provided
      if (table_id) {
        // A bill settled straight away frees the table — no "mark paid" step.
        const tableStatus = billStatus === 'draft' ? 'occupied' : 'empty';
        await transaction.request()
          .input('table_id', sql.UniqueIdentifier, table_id)
          .input('business_id', sql.UniqueIdentifier, req.user.business_id)
          .input('table_status', sql.NVarChar(20), tableStatus)
          .query(`
            UPDATE tables SET status = @table_status
            WHERE id = @table_id AND business_id = @business_id
          `);
      }

      // Atomically decrement stock — final concurrency guard.
      // AND stock_quantity >= @qty prevents negative stock if another request
      // consumed inventory between our read above and this write.
      if (inventoryEnabled) {
        for (const li of lineItems) {
          const ok = await decrementLineStock(transaction, req.user.business_id, li, itemMap, variantMap, { billId, at: saleTime });
          if (!ok) {
            await transaction.rollback();
            return res.status(409).json({
              error: 'Insufficient stock',
              items: [{ item_name: li.item_name, item_id: li.item_id, variant_id: li.variant_id }],
            });
          }
          const recipeOk = await decrementRecipe(transaction, li, recipeMap);
          if (!recipeOk) {
            await transaction.rollback();
            return res.status(409).json({
              error: 'Insufficient stock',
              items: [{ item_name: li.item_name, item_id: li.item_id }],
            });
          }
          // Which batches the stock came from (oldest first, or the pick).
          if (batchesOn) await batches.allocate(transaction, req.user.business_id, billId, li);
        }
      }

      await snapshotBillCosts(transaction, req.user.business_id, billId);
      // Held from the order screen ("send to kitchen"): its first KOT. A bill
      // settled on the spot is saved as a draft and finalized straight after,
      // without send_kot — the kitchen gets nothing for it.
      const kots = billStatus === 'draft' && send_kot === true
        ? await issueKot(transaction, req.user.business_id, billId, { userId: req.user.user_id })
        : [];
      await transaction.commit();
      // Real-time: stock moved — billing screens re-read their item list.
      if (inventoryEnabled) broadcast(req.user.business_id, { type: 'stock' });
      if (kots.length) broadcast(req.user.business_id, { type: 'kot' });

      // The bill is saved — keep the customers table in step. Not awaited and
      // never throws (customers.js), so it cannot affect this sale.
      // Points are credited once the customer row exists (the sweep is idempotent).
      Promise.resolve(upsertCustomer(req.user.business_id, customer_phone, customer_name, customer_address, customer_gstin,
        { birthday: customer_birthday, anniversary: customer_anniversary }))
        .then(() => loyalty.sweep(req.user.business_id));

      // A bill created already-finalized (the common offline-queue shape: order
      // and settle in one moment) may contain warranty-eligible items. Not
      // awaited — see autoCreateWarranties above.
      if (billStatus === 'finalized') {
        autoCreateWarranties(req.user.business_id, billId, req.user.user_id);
      }

      // Collect stock targets that just crossed below their threshold (stock was
      // above before, at/below after). Bundle into one notification. For variant
      // lines the variant's own stock/threshold is used; otherwise the item's.
      if (inventoryEnabled) {
        (async () => {
          try {
            const lowItems = collectLowStock(lineItems, itemMap, variantMap, requested);
            logger.info({ lowItems }, '[FCM] sending low-stock notification');
            await sendLowStockNotification(pool, sql, req.user.business_id, lowItems);
          } catch (err) {
            logger.error({ err }, '[FCM] low-stock notification error');
          }
        })();
      }

      const created = await fetchBill(billId, req.user.business_id);

      // Real-time: a new draft appears on the kitchen queue and (depending on
      // whether it has a table) on the tables screen or the open-orders list.
      if (billStatus === 'draft') {
        broadcast(req.user.business_id, { type: 'kitchen' });
        broadcast(req.user.business_id,
          { type: created.table_id ? 'tables' : 'drafts' });
      }

      // Audit — fire-and-forget after the transaction commits
      audit.logBillCreated(
        { user_id: req.user.user_id, user_name: req.user.name || null },
        { id: billId, business_id: req.user.business_id, bill_number: billNumber, total, payment_mode, status: billStatus },
        lineItems,
      );

      return res.status(201).json({
        ...created,
        ...(redeemPlan.points ? { loyalty_redeemed_points: redeemPlan.points } : {}),
        kots,
      });
    } catch (err) {
      await transaction.rollback();
      throw err;
    }
  } catch (err) {
    if (err instanceof PricelessLineError) {
      return res.status(400).json({ error: err.message });
    }
    logger.error({ err }, 'Create bill error');
    return res.status(500).json({ error: 'Failed to create bill' });
  }
});

// GET /api/bills
router.get('/', requireAuth, async (req, res) => {
  const { from, to, search } = req.query;

  try {
    await poolConnect;
    const request = pool.request()
      .input('business_id', sql.UniqueIdentifier, req.user.business_id);

    // Validate supplied date strings before touching the DB
    if (from && !isValidDateString(from)) {
      return res.status(400).json({ error: 'from must be a valid date in YYYY-MM-DD format' });
    }
    if (to && !isValidDateString(to)) {
      return res.status(400).json({ error: 'to must be a valid date in YYYY-MM-DD format' });
    }

    // History lists issued bills: an open draft is not a bill yet and lives in
    // Open Orders. A draft voided before settling stays — owners check those.
    let where = "b.business_id = @business_id AND b.status <> 'draft'";
    // A bill's date is when it was finalized; a draft (or a draft voided
    // before settling) has only its order time.
    const billDate = 'COALESCE(b.finalized_at, b.created_at)';

    if (from && to) {
      // Explicit range: >= start of from-day, < start of day after to
      const { start: fromDt, end: toDt } = dateRange(from, to);
      request.input('from_dt', sql.DateTime2, fromDt);
      request.input('to_dt',   sql.DateTime2, toDt);
      where += ` AND ${billDate} >= @from_dt AND ${billDate} < @to_dt`;
    } else if (from) {
      // Only lower bound supplied — from that day onward
      const { start: fromDt } = dayRange(from);
      request.input('from_dt', sql.DateTime2, fromDt);
      where += ` AND ${billDate} >= @from_dt`;
    } else {
      // No range supplied — default to today (UTC calendar day)
      const dateStr = todayUtc();
      const { start: fromDt, end: toDt } = dayRange(dateStr);
      request.input('from_dt', sql.DateTime2, fromDt);
      request.input('to_dt',   sql.DateTime2, toDt);
      where += ` AND ${billDate} >= @from_dt AND ${billDate} < @to_dt`;
    }
    if (search) {
      request.input('search', sql.NVarChar(100), `%${search}%`);
      // warranty_extra_data is a JSON [{label, value}] array; a plain LIKE over
      // it matches both label names and values (no OPENJSON — see migration 050).
      // ponytail: searching the literal words "label"/"value" matches every bill
      // with extra fields; strip the JSON keys if that ever bites.
      where += ' AND (b.bill_number LIKE @search OR b.customer_phone LIKE @search OR b.customer_name LIKE @search OR b.warranty_extra_data LIKE @search)';
    }

    const billsResult = await request.query(`
      SELECT b.id, b.business_id, b.bill_number, b.order_no, b.table_id, b.customer_name, b.customer_phone,
             b.customer_address, b.customer_gstin,
             b.subtotal, b.tax_amount, b.discount_amount, b.charges_amount, b.additional_charges,
             b.warranty_extra_data,
             b.total, b.round_off, b.payment_mode, b.status, b.void_reason,
             b.payment_status, b.credit_amount, b.credit_collected,
             b.created_by_user_id, b.created_at, b.finalized_at, b.receipt_token,
             COALESCE(fu.name, cu.name) AS billed_by
      FROM bills b
      LEFT JOIN users fu ON fu.id = b.finalized_by_user_id
      LEFT JOIN users cu ON cu.id = b.created_by_user_id
      WHERE ${where}
      ORDER BY ${billDate} DESC
    `);

    if (billsResult.recordset.length === 0) return res.json([]);

    const { clause: billClause, bind: bindBills } = inParams(billsResult.recordset.map((b) => b.id));
    const itemsResult = await bindBills(pool.request()).query(`
      SELECT bi.id, bi.bill_id, bi.item_id, bi.variant_id, bi.item_name, bi.quantity, bi.unit_price, bi.tax_rate, bi.hsn_code, bi.line_total, bi.discount_amount, bi.batch_id,
             bi.kitchen_status, bi.kitchen_done_at
      FROM bill_items bi
      ${BILL_ITEMS_JOIN}
      WHERE bi.bill_id IN (${billClause})
      ${BILL_ITEMS_ORDER}
    `);

    const itemsByBill = {};
    for (const item of itemsResult.recordset) {
      if (!itemsByBill[item.bill_id]) itemsByBill[item.bill_id] = [];
      itemsByBill[item.bill_id].push(item);
    }

    const bills = billsResult.recordset.map((b) => ({
      ...attachCharges(b),
      items: itemsByBill[b.id] || [],
    }));

    await attachPayments(bills);
    return res.json(await attachCreditInfo(bills));
  } catch (err) {
    logger.error({ err }, 'Get bills error');
    return res.status(500).json({ error: 'Failed to fetch bills' });
  }
});

// GET /api/bills/drafts
// Every open order — the "Open Orders" queue. A server can build these on the
// billing page or at a table; a cashier/owner picks them up and finalizes them.
// Table drafts carry table_number so the list can label them.
// Declared before '/:id' so the literal path wins the route match.
router.get('/drafts', requireAuth, async (req, res) => {
  try {
    await poolConnect;
    const billsResult = await pool.request()
      .input('business_id', sql.UniqueIdentifier, req.user.business_id)
      .query(`
        SELECT b.id, b.business_id, b.bill_number, b.order_no, b.table_id, b.customer_name, b.customer_phone,
               b.customer_address, b.customer_gstin,
               b.subtotal, b.tax_amount, b.discount_amount, b.charges_amount, b.additional_charges,
             b.warranty_extra_data,
               b.total, b.round_off, b.payment_mode, b.status, b.price_list_id,
               b.printed_at, b.supply_type,
               b.created_by_user_id, b.created_at, b.receipt_token,
               -- See the single-bill query above: an accepted online order
               -- carries its advance and UPI reference here, which is what the
               -- counter needs before handing a delivery over.
               o.order_number AS online_order_number,
               o.fulfilment   AS online_fulfilment,
               o.address      AS online_address,
               o.paid_amount  AS online_paid_amount,
               o.payment_txn_id AS online_payment_txn_id,
               o.payment_status AS online_payment_status,
               t.table_number
        FROM bills b
        LEFT JOIN online_orders o ON o.bill_id = b.id
        LEFT JOIN tables t ON t.id = b.table_id AND t.business_id = b.business_id
        WHERE b.business_id = @business_id
          AND b.status = 'draft'
        ORDER BY b.created_at DESC
      `);

    if (billsResult.recordset.length === 0) return res.json([]);

    const { clause: billClause, bind: bindBills } = inParams(billsResult.recordset.map((b) => b.id));
    const itemsResult = await bindBills(pool.request()).query(`
      SELECT bi.id, bi.bill_id, bi.item_id, bi.variant_id, bi.item_name, bi.quantity, bi.unit_price, bi.tax_rate, bi.hsn_code, bi.line_total, bi.discount_amount, bi.batch_id,
             bi.kitchen_status, bi.kitchen_done_at
      FROM bill_items bi
      ${BILL_ITEMS_JOIN}
      WHERE bi.bill_id IN (${billClause})
      ${BILL_ITEMS_ORDER}
    `);

    const itemsByBill = {};
    for (const item of itemsResult.recordset) {
      if (!itemsByBill[item.bill_id]) itemsByBill[item.bill_id] = [];
      itemsByBill[item.bill_id].push(item);
    }

    const bills = billsResult.recordset.map((b) => ({
      ...attachCharges(b),
      items: itemsByBill[b.id] || [],
    }));

    return res.json(bills);
  } catch (err) {
    logger.error({ err }, 'Get draft bills error');
    return res.status(500).json({ error: 'Failed to fetch draft bills' });
  }
});

// ---------------------------------------------------------------------------
// GET /api/bills/charges/suggestions?limit=20
//
// Charge descriptions this business has used before (Delivery, Packaging,
// Service, ...) for the billing screen's autocomplete — most-used first.
// Descriptions only: the amount is entered afresh on every bill.
//
// Aggregated in Node from the JSON on the most recent bills that carry charges
// (no OPENJSON, so it works on any SQL Server compatibility level). Names are
// grouped case-insensitively; the most recent spelling wins.
//
// Declared before '/:id' so the literal path wins the route match.
// ---------------------------------------------------------------------------
router.get('/charges/suggestions', requireAuth, async (req, res) => {
  try {
    await poolConnect;
    const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || 20, 1), 50);

    const result = await pool.request()
      .input('business_id', sql.UniqueIdentifier, req.user.business_id)
      .query(`
        SELECT TOP (500) additional_charges, created_at
        FROM bills
        WHERE business_id = @business_id
          AND status <> 'voided'
          AND additional_charges IS NOT NULL
        ORDER BY created_at DESC
      `);

    // Rows arrive newest first, so the first sighting of a name carries its
    // latest spelling and date; later sightings only bump the count.
    const agg = new Map();
    for (const row of result.recordset) {
      for (const c of attachCharges(row).additional_charges) {
        const name = String(c.name || '').trim();
        if (!name) continue;
        const key = name.toLowerCase();
        const cur = agg.get(key);
        if (cur) {
          cur.uses += 1;
        } else {
          agg.set(key, { name, uses: 1, last_used_at: row.created_at });
        }
      }
    }

    const out = [...agg.values()]
      .sort((a, b) =>
        b.uses - a.uses ||
        new Date(b.last_used_at) - new Date(a.last_used_at))
      .slice(0, limit);

    return res.json(out);
  } catch (err) {
    logger.error({ err }, 'charge suggestions error');
    return res.status(500).json({ error: 'Failed to load charge suggestions' });
  }
});

// ---------------------------------------------------------------------------
// GET /api/bills/customers/search?q=<name or phone>&limit=8
//
// Past customers of this business, for the billing screen's name/phone
// autocomplete. Matches on either field so one endpoint serves both inputs.
//
// Reads the `customers` table (migration 046), which the bill routes keep in
// step after each commit, with a throttled catch-up sync for anything missed.
// The name is the customer's latest one (people correct a typo on a later
// visit); visits are counted from bills so a regular appears before a one-off.
//
// The response shape is unchanged from when this scanned bills directly, so
// installed apps keep working without an update.
//
// Not owner-gated: a cashier taking an order needs it. It exposes nothing the
// cashier cannot already see on the bill history.
// ---------------------------------------------------------------------------
router.get('/customers/search', requireAuth, async (req, res) => {
  try {
    await poolConnect;
    const q = String(req.query.q || '').trim();
    if (q.length < 2) return res.json([]);

    const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || 8, 1), 20);

    // Digits-only copy so "98765 43210", "+91 9876543210" and "9876543210"
    // all match the same stored number. customers.phone is canonical 10-digit,
    // so a typed full "919876543210" is reduced the same way.
    const rawDigits = q.replace(/\D/g, '');
    const digits = rawDigits.length > 10 ? canonicalPhone(rawDigits) : rawDigits;

    // Catch-up sync in the background (throttled) — never on the typing path.
    // Every bill save already upserts its customer, so this only mops up
    // stragglers, which then show from the next keystroke.
    syncCustomers(req.user.business_id)
      .catch((err) => logger.warn({ err }, 'customer sync before search failed'));

    const result = await pool.request()
      .input('business_id', sql.UniqueIdentifier, req.user.business_id)
      .input('name_like', sql.NVarChar(200), `%${q}%`)
      .input('phone_like', sql.NVarChar(20), digits ? `%${digits}%` : '~no~match~')
      .query(`
        SELECT TOP (${limit})
          c.name             AS customer_name,
          c.phone            AS customer_phone,
          c.address          AS customer_address,
          c.gstin            AS customer_gstin,
          v.visits,
          v.last_bill_at
        FROM customers c
        OUTER APPLY (
          SELECT COUNT(*) AS visits, MAX(b.created_at) AS last_bill_at
          FROM bills b
          WHERE b.business_id = c.business_id AND ${billPhoneMatch('c.phone')}
        ) v
        WHERE c.business_id = @business_id
          AND (c.name LIKE @name_like OR c.phone LIKE @phone_like)
        ORDER BY v.visits DESC, v.last_bill_at DESC`);

    // The same person often appears as 9876543210 and 919876543210. Collapse on
    // the last 10 digits so the list does not offer the same customer twice.
    const seen = new Map();
    for (const r of result.recordset) {
      const phone = String(r.customer_phone || '').trim();
      const key = phone.replace(/\D/g, '').slice(-10) || phone;
      const existing = seen.get(key);
      if (!existing || Number(r.visits) > existing.visits) {
        seen.set(key, {
          customer_name: r.customer_name || '',
          customer_phone: phone,
          customer_address: r.customer_address || '',
          customer_gstin: r.customer_gstin || '',
          visits: Number(r.visits),
          last_bill_at: r.last_bill_at,
        });
      }
    }

    return res.json([...seen.values()]);
  } catch (err) {
    logger.error({ err }, 'customer search error');
    return res.status(500).json({ error: 'Failed to search customers' });
  }
});

router.get('/:id', requireAuth, async (req, res) => {
  try {
    await poolConnect;
    const bill = await fetchBill(req.params.id, req.user.business_id);
    if (!bill) return res.status(404).json({ error: 'Bill not found' });
    return res.json(bill);
  } catch (err) {
    logger.error({ err }, 'Get bill error');
    return res.status(500).json({ error: 'Failed to fetch bill' });
  }
});

// Settles a draft by what the customer handed over — several parts (a split),
// money for old credit bills (`collections`, from the Credit lines on the
// billing screen), or both — all or nothing.
//
// The tenders cover this bill's payable PLUS the old dues being collected. The
// old bills are paid first, from the money modes only (credit cannot pay
// credit) — see pourIntoModes — and this bill keeps what each mode has left,
// plus any credit part. ₹700 bill + ₹300 old due, paid Cash 600 + UPI 400:
// the old bill gets ₹300 cash; this bill records Cash 300 + UPI 400.
//
// Without a split, `mode` (or the draft's own mode) pays all of it. Returns
// { row } like the single-mode UPDATE's OUTPUT, plus `creditPart` and
// `collected`, or { status, error }.
async function finalizeWithTenders(billId, businessId, userId, { mode, split, collections, saleTime = null }) {
  const transaction = pool.transaction();
  await transaction.begin();
  const fail = async (status, error) => {
    await transaction.rollback();
    return { status, error };
  };
  try {
    // The draft first, locked: its payable decides everything below.
    const draft = (await transaction.request()
      .input('id', sql.UniqueIdentifier, billId)
      .input('business_id', sql.UniqueIdentifier, businessId)
      .query(`
        SELECT id, table_id, bill_number, payment_mode, customer_name, customer_phone,
               total, discount_amount, round_off
        FROM bills WITH (UPDLOCK, ROWLOCK)
        WHERE id = @id AND business_id = @business_id AND status = 'draft'
      `)).recordset[0];
    if (!draft) return fail(404, 'Draft bill not found');
    const payable = payableOf(draft.total, draft.discount_amount, draft.round_off);

    let collect = [];
    if (collections.length) {
      const checked = await checkCollections(transaction.request(), businessId, collections);
      if (checked.error) return fail(409, checked.error);
      collect = checked.list;
    }
    const collected = round2(collect.reduce((s, c) => s + c.amount, 0));

    // Everything handed over: the parts, or one mode for all of it.
    const tenders = split || {
      rows: [{ mode: mode || draft.payment_mode, amount: round2(payable + collected) }],
      sum: round2(payable + collected),
    };
    const mismatch = split && fitSplit(split, round2(payable + collected));
    if (mismatch) return fail(400, mismatch);

    const poured = pourIntoModes(collect, tenders.rows);
    if (poured.error) return fail(400, poured.error);

    // This bill's own parts: what each money mode has left, and any credit.
    const parts = [];
    for (const t of tenders.rows) {
      if (t.mode === 'credit') parts.push({ mode: 'credit', amount: t.amount });
      else if (poured.left.get(t.mode) > 0.004) parts.push({ mode: t.mode, amount: poured.left.get(t.mode) });
    }
    const billMode = parts.length > 1 ? 'split' : (parts[0] || tenders.rows[0]).mode;
    const creditPart = parts.length > 1
      ? (parts.find((p) => p.mode === 'credit') || {}).amount ?? null
      : null;
    // A credit part needs someone to owe it, exactly like a whole-bill credit.
    if (creditPart && (!draft.customer_name || !draft.customer_phone)) {
      return fail(400, 'Customer name and phone are required for a credit bill');
    }

    const settled = await transaction.request()
      .input('id', sql.UniqueIdentifier, draft.id)
      .input('payment_mode', sql.NVarChar(20), billMode)
      .input('payment_status', sql.NVarChar(20),
        billMode === 'credit' || creditPart ? 'unpaid' : 'paid')
      .input('credit_amount', sql.Decimal(10, 2), creditPart)
      .input('credit_collected', sql.Decimal(10, 2), collected > 0 ? collected : null)
      .input('finalized_by_user_id', sql.UniqueIdentifier, userId)
      .input('business_id', sql.UniqueIdentifier, businessId)
      .input('sale_time', sql.DateTime2, saleTime)
      .query(`
        ${NUMBER_DRAFT_SQL}
        UPDATE bills
        SET status = 'finalized', finalized_at = COALESCE(@sale_time, SYSUTCDATETIME()),
            finalized_by_user_id = @finalized_by_user_id,
            payment_mode = @payment_mode,
            payment_status = @payment_status, credit_amount = @credit_amount,
            credit_collected = @credit_collected
        OUTPUT INSERTED.bill_number
        WHERE id = @id
        ${REDATE_SALE_SQL}
        ${HELD_STOCK_SQL}
      `);
    if (parts.length > 1) await insertPayments(transaction.request(), draft.id, parts);
    await recordCreditPayments(transaction, businessId, poured.rows, draft.id);
    await transaction.commit();
    const billNumber = settled.recordset?.[0]?.bill_number ?? draft.bill_number;
    return { row: { ...draft, bill_number: billNumber, payment_mode: billMode }, creditPart, collected,
      takeHeld: wantsHeldStock(settled) };
  } catch (err) {
    try { await transaction.rollback(); } catch (_) {}
    throw err;
  }
}

// Appended to the finalize statement: does this bill hold online/QR lines that
// took no stock, in a shop that maintains batches? Same batch, no extra trip.
const HELD_STOCK_SQL = `
  SELECT CASE WHEN EXISTS (SELECT 1 FROM bill_items WHERE bill_id = @id AND stock_taken = 0
                             AND (item_id IS NOT NULL OR variant_id IS NOT NULL))
               AND EXISTS (SELECT 1 FROM businesses WHERE id = @business_id
                             AND inventory_enabled = 1 AND batch_tracking_enabled = 1)
              THEN 1 ELSE 0 END AS take_held;`;
const wantsHeldStock = (result) =>
  (result && result.recordsets || []).some((rs) => rs && rs[0] && rs[0].take_held === 1);

/**
 * After a bill is settled: in a shop that maintains batches, take the stock
 * its online/QR lines never took (stock_taken = 0), so the sale is costed
 * from batches like any other. Runs after the finalize, in its own
 * transaction, and NEVER fails it: a line that is short (or untracked) is
 * skipped and stays stock_taken = 0 — settling works exactly as before.
 * Each line is all-or-nothing under its own savepoint (stock + recipe).
 */
async function takeHeldStock(businessId, billId) {
  try {
    const lines = (await pool.request()
      .input('bill_id', sql.UniqueIdentifier, billId)
      .query(`SELECT id, item_id, variant_id, item_name, quantity, batch_id FROM bill_items
              WHERE bill_id = @bill_id AND stock_taken = 0
                AND (item_id IS NOT NULL OR variant_id IS NOT NULL)`)).recordset;
    if (!lines.length) return;

    const tx = pool.transaction();
    await tx.begin();
    try {
      const recipeMap = await loadRecipeMap(tx, businessId, lines);
      let took = 0;
      for (const li of lines) {
        const item = (await tx.request().input('id', sql.UniqueIdentifier, li.item_id)
          .query('SELECT id, stock_quantity FROM items WHERE id = @id')).recordset[0];
        const variant = li.variant_id ? (await tx.request().input('id', sql.UniqueIdentifier, li.variant_id)
          .query('SELECT id, stock_quantity FROM item_variants WHERE id = @id')).recordset[0] : null;
        const itemMap = { [li.item_id]: item || { stock_quantity: null } };
        const variantMap = li.variant_id ? { [li.variant_id]: variant } : {};
        await tx.request().query('SAVE TRANSACTION held_line');
        const ok = await decrementLineStock(tx, businessId, li, itemMap, variantMap, { billId })
          && await decrementRecipe(tx, li, recipeMap);
        if (!ok) {
          await tx.request().query('ROLLBACK TRANSACTION held_line');
          continue;
        }
        await batches.allocate(tx, businessId, billId, li);
        await tx.request().input('id', sql.UniqueIdentifier, li.id)
          .query('UPDATE bill_items SET stock_taken = 1 WHERE id = @id');
        took++;
      }
      if (took) await snapshotBillCosts(tx, businessId, billId);
      await tx.commit();
      if (took) broadcast(businessId, { type: 'stock' });
    } catch (err) {
      try { await tx.rollback(); } catch (_) {}
      throw err;
    }
  } catch (err) {
    logger.error({ err, billId }, 'take held stock at finalize failed');
  }
}

// PUT /api/bills/:id/finalize
router.put('/:id/finalize', requireAuth, cashierOrOwner, async (req, res) => {
  // The mode money was ACTUALLY taken in, which is only known now. A held bill
  // stores whatever was selected when it was parked, and reopening it to settle
  // by UPI used to keep the original 'cash' — so history, reports and the
  // credit ledger all reported the wrong tender. Optional: callers that do not
  // send it keep the stored mode, which is what every offline-queued finalize
  // relies on.
  const { payment_mode, payments, collect, warranty_extra_data, finalized_at, offer_id } = req.body || {};
  // Optional back-dated sale time (bill-date-picker). Any past date; a future
  // or unparseable one falls back to server time.
  const saleTime = clientSaleTime(finalized_at, Date.now(), Infinity);
  if (payment_mode !== undefined && !validPaymentModes.includes(payment_mode)) {
    return res.status(400).json({ error: `payment_mode must be one of: ${validPaymentModes.join(', ')}` });
  }
  const split = payment_mode === 'split' ? parsePayments(payments) : null;
  if (split && split.error) return res.status(400).json({ error: split.error });
  // Old credit bills the customer is paying off with this one.
  const collections = parseCollections(collect);
  if (collections.error) return res.status(400).json({ error: collections.error });
  // Warranty details (migration 065) — optional, same validation as create.
  // Covers a bill drafted/held before this field existed: the cashier can
  // still attach them right at the moment it's actually settled.
  const warrantyExtraDataInvalid = validateExtraData(warranty_extra_data);
  if (warrantyExtraDataInvalid) {
    return res.status(400).json({ error: warrantyExtraDataInvalid });
  }
  let tendered = null;
  try {
    await poolConnect;
    let finalizedRow;
    let takeHeld = false;
    if (split || collections.list.length) {
      tendered = await finalizeWithTenders(req.params.id, req.user.business_id,
        req.user.user_id, { mode: payment_mode, split, collections: collections.list, saleTime });
      if (tendered.error) return res.status(tendered.status).json({ error: tendered.error });
      finalizedRow = tendered.row;
      takeHeld = tendered.takeHeld;
    } else {
      // The app finalizes a bill in two steps: create as draft, then finalize.
      // So the credit → unpaid decision has to happen HERE, not only at create.
      // A credit bill becomes a finalized-but-unpaid sale (money collected later
      // via the Credit tab); every other mode is paid on finalize.
      // A transaction so the draft's new number holds its lock (NUMBER_DRAFT_SQL).
      const transaction = pool.transaction();
      await transaction.begin();
      let result;
      try {
        result = await transaction.request()
        .input('id', sql.UniqueIdentifier, req.params.id)
        .input('business_id', sql.UniqueIdentifier, req.user.business_id)
        .input('payment_mode', sql.NVarChar(20), payment_mode ?? null)
        .input('finalized_by_user_id', sql.UniqueIdentifier, req.user.user_id)
        .input('sale_time', sql.DateTime2, saleTime)
        .query(`
          ${NUMBER_DRAFT_SQL}
          UPDATE bills
          SET status = 'finalized',
              -- The sale date: a bill held for days is dated when settled.
              finalized_at = COALESCE(@sale_time, SYSUTCDATETIME()),
              -- Who settled it — "Billed by" (the waiter who held it is the creator).
              finalized_by_user_id = @finalized_by_user_id,
              payment_mode = COALESCE(@payment_mode, payment_mode),
              -- Derived from the INCOMING mode, not the stored one: switching a
              -- held bill to credit has to make it unpaid, or it never reaches
              -- the Credit tab.
              payment_status = CASE WHEN COALESCE(@payment_mode, payment_mode) = 'credit'
                                    THEN 'unpaid' ELSE 'paid' END
          OUTPUT INSERTED.id, INSERTED.table_id, INSERTED.bill_number,
                 INSERTED.payment_mode, INSERTED.customer_name, INSERTED.customer_phone
          WHERE id = @id AND business_id = @business_id AND status = 'draft'
          -- Stock left the shelf when the draft was created; re-date it too.
          ${REDATE_SALE_SQL}
          ${HELD_STOCK_SQL}
        `);
        await transaction.commit();
      } catch (err) {
        try { await transaction.rollback(); } catch (_) {}
        throw err;
      }

      if (result.rowsAffected[0] === 0) {
        return res.status(404).json({ error: 'Draft bill not found' });
      }
      finalizedRow = result.recordset[0];
      takeHeld = wantsHeldStock(result);
    }

    // A credit finalize with no customer is unrecoverable in the Credit tab
    // (nothing to group by). The client enforces name+phone, but guard here too.
    if (finalizedRow.payment_mode === 'credit' &&
        (!finalizedRow.customer_name || !finalizedRow.customer_phone)) {
      logger.warn(
        { bill_id: req.params.id },
        'credit bill finalized without customer name/phone',
      );
    }

    await offers.markUsed(pool, req.user.business_id, req.params.id, offer_id, finalizedRow.customer_phone)
      .catch((err) => logger.warn({ err }, 'offer mark failed (bill unaffected)'));

    const { table_id: tableId, bill_number: billNumber } = finalizedRow;
    if (tableId) {
      await pool.request()
        .input('table_id', sql.UniqueIdentifier, tableId)
        .input('business_id', sql.UniqueIdentifier, req.user.business_id)
        .query(`
          UPDATE tables SET status = 'empty'
          WHERE id = @table_id AND business_id = @business_id
        `);
    }

    if (Array.isArray(warranty_extra_data) && warranty_extra_data.length > 0) {
      await pool.request()
        .input('id', sql.UniqueIdentifier, req.params.id)
        .input('business_id', sql.UniqueIdentifier, req.user.business_id)
        .input('warranty_extra_data', sql.NVarChar(sql.MAX), JSON.stringify(warranty_extra_data))
        .query(`
          UPDATE bills SET warranty_extra_data = @warranty_extra_data
          WHERE id = @id AND business_id = @business_id
        `);
    }

    if (takeHeld) await takeHeldStock(req.user.business_id, req.params.id);

    const bill = await fetchBill(req.params.id, req.user.business_id);

    // A draft just settled may contain warranty-eligible items. Not awaited —
    // see autoCreateWarranties above.
    autoCreateWarranties(req.user.business_id, req.params.id, req.user.user_id);
    loyalty.sweep(req.user.business_id);

    audit.logBillFinalized(
      { user_id: req.user.user_id, user_name: req.user.name || null },
      { id: req.params.id, business_id: req.user.business_id, bill_number: billNumber },
    );

    // Real-time: a finalized order leaves the kitchen queue and frees/updates its
    // table or the open-orders list.
    broadcast(req.user.business_id, { type: 'kitchen' });
    broadcast(req.user.business_id, { type: bill.table_id ? 'tables' : 'drafts' });
    // A finalized credit bill, a credit part, or old dues paid off all change
    // the debtor list — refresh the Credit tab.
    if (finalizedRow.payment_mode === 'credit' ||
        (tendered && (tendered.creditPart || tendered.collected > 0))) {
      broadcast(req.user.business_id, { type: 'credit' });
    }

    return res.json(bill);
  } catch (err) {
    logger.error({ err }, 'Finalize bill error');
    return res.status(500).json({ error: 'Failed to finalize bill' });
  }
});

// PUT /api/bills/:id/mark-printed
//
// Pay after print (Billing Setup): the draft's bill was printed WITHOUT a
// payment mode and handed over; the customer pays later and the bill is
// finalized then, with the mode actually used. Stamps printed_at and shows the
// table as 'billed' until finalize/void frees it. Editing the draft clears the
// stamp (add-items / update-items), so a changed bill is printed again.
router.put('/:id/mark-printed', requireAuth, async (req, res) => {
  try {
    await poolConnect;
    // The printed bill goes to the customer, so it takes its real number now.
    const transaction = pool.transaction();
    await transaction.begin();
    let result;
    try {
      result = await transaction.request()
        .input('id', sql.UniqueIdentifier, req.params.id)
        .input('business_id', sql.UniqueIdentifier, req.user.business_id)
        .query(`
          ${NUMBER_DRAFT_SQL}
          UPDATE bills SET printed_at = SYSUTCDATETIME()
          OUTPUT INSERTED.table_id
          WHERE id = @id AND business_id = @business_id AND status = 'draft'
        `);
      await transaction.commit();
    } catch (err) {
      try { await transaction.rollback(); } catch (_) {}
      throw err;
    }
    if (result.rowsAffected[0] === 0) {
      return res.status(404).json({ error: 'Draft bill not found' });
    }
    const tableId = result.recordset[0].table_id;
    if (tableId) {
      // Only while the bill is still open: a finalize landing between the two
      // statements has already freed the table, and 'billed' with no bill
      // would block QR orders on it.
      await pool.request()
        .input('id', sql.UniqueIdentifier, req.params.id)
        .input('table_id', sql.UniqueIdentifier, tableId)
        .input('business_id', sql.UniqueIdentifier, req.user.business_id)
        .query(`
          UPDATE tables SET status = 'billed'
          WHERE id = @table_id AND business_id = @business_id
            AND EXISTS (SELECT 1 FROM bills
                        WHERE id = @id AND business_id = @business_id AND status = 'draft')
        `);
    }
    broadcast(req.user.business_id, { type: tableId ? 'tables' : 'drafts' });
    return res.json(await fetchBill(req.params.id, req.user.business_id));
  } catch (err) {
    logger.error({ err }, 'Mark bill printed error');
    return res.status(500).json({ error: 'Failed to mark bill printed' });
  }
});

// PUT /api/bills/:id/table — seat an open order (counter/parcel draft) at a
// table, or move it from one table to another. Only onto a table with no open
// bill: two drafts on one table would leave one unreachable. The new table
// takes the draft's state (billed once printed), the old one is freed. One
// statement in a transaction, so a second device seating another order on the
// same table waits on the lock and then sees it taken.
router.put('/:id/table', requireAuth, async (req, res) => {
  const { table_id } = req.body || {};
  if (typeof table_id !== 'string' || !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(table_id)) {
    return res.status(400).json({ error: 'table_id must be a valid UUID' });
  }
  try {
    await poolConnect;
    const transaction = pool.transaction();
    await transaction.begin();
    let row;
    try {
      const result = await transaction.request()
        .input('id', sql.UniqueIdentifier, req.params.id)
        .input('table_id', sql.UniqueIdentifier, table_id)
        .input('business_id', sql.UniqueIdentifier, req.user.business_id)
        .query(`
          SET NOCOUNT ON;
          DECLARE @found BIT = 0, @old UNIQUEIDENTIFIER, @printed DATETIME2;
          SELECT @found = 1, @old = table_id, @printed = printed_at
          FROM bills WITH (UPDLOCK, ROWLOCK)
          WHERE id = @id AND business_id = @business_id AND status = 'draft';
          IF @found = 0 BEGIN SELECT 'not_found' AS err; RETURN; END
          IF NOT EXISTS (SELECT 1 FROM tables WITH (UPDLOCK, ROWLOCK)
                         WHERE id = @table_id AND business_id = @business_id)
            BEGIN SELECT 'no_table' AS err; RETURN; END
          IF EXISTS (SELECT 1 FROM bills
                     WHERE table_id = @table_id AND business_id = @business_id
                       AND status NOT IN ('voided', 'finalized') AND id <> @id)
            BEGIN SELECT 'table_busy' AS err; RETURN; END
          UPDATE bills SET table_id = @table_id
          WHERE id = @id AND business_id = @business_id;
          UPDATE tables SET status = CASE WHEN @printed IS NULL THEN 'occupied' ELSE 'billed' END
          WHERE id = @table_id AND business_id = @business_id;
          IF @old IS NOT NULL AND @old <> @table_id
            UPDATE tables SET status = 'empty'
            WHERE id = @old AND business_id = @business_id
              AND NOT EXISTS (SELECT 1 FROM bills
                              WHERE table_id = @old AND business_id = @business_id
                                AND status NOT IN ('voided', 'finalized'));
          SELECT NULL AS err;
        `);
      row = result.recordset[0] || {};
      await transaction.commit();
    } catch (err) {
      try { await transaction.rollback(); } catch (_) {}
      throw err;
    }
    if (row.err === 'not_found') return res.status(404).json({ error: 'Draft bill not found' });
    if (row.err === 'no_table') return res.status(404).json({ error: 'Table not found' });
    if (row.err === 'table_busy') return res.status(409).json({ error: 'That table already has an open order' });
    // Both lists change: the order leaves Open Orders' counter list (or its
    // old table) and lands on the table.
    broadcast(req.user.business_id, { type: 'tables' });
    broadcast(req.user.business_id, { type: 'drafts' });
    return res.json(await fetchBill(req.params.id, req.user.business_id));
  } catch (err) {
    logger.error({ err }, 'Move bill to table error');
    return res.status(500).json({ error: 'Failed to move order to table' });
  }
});

// PUT /api/bills/:id/add-items
router.put('/:id/add-items', requireAuth, async (req, res) => {
  const { items, send_kot } = req.body;

  if (!items || !Array.isArray(items) || items.length === 0) {
    return res.status(400).json({ error: 'items array is required' });
  }
  const qtyError = badQuantity(items);
  if (qtyError) return res.status(400).json({ error: qtyError });

  let addedLineItems = [];
  let kots = [];

  try {
    await poolConnect;

    const transaction = pool.transaction();
    await transaction.begin();

    try {
      // Read bill status, inventory flag, and item data inside the transaction
      // so they are consistent with the stock update that follows (no TOCTOU gap).
      const billCheck = await transaction.request()
        .input('id', sql.UniqueIdentifier, req.params.id)
        .input('business_id', sql.UniqueIdentifier, req.user.business_id)
        .query(`
          SELECT b.id, b.status, bs.inventory_enabled, bs.round_off_enabled, bs.gst_enabled, bs.staff_can_edit_price, bs.batch_tracking_enabled
          FROM bills b
          JOIN businesses bs ON bs.id = b.business_id
          WHERE b.id = @id AND b.business_id = @business_id
        `);

      if (billCheck.recordset.length === 0) {
        await transaction.rollback();
        return res.status(404).json({ error: 'Bill not found' });
      }
      if (billCheck.recordset[0].status !== 'draft') {
        await transaction.rollback();
        return res.status(409).json({ error: 'Can only add items to a draft bill' });
      }
      const inventoryEnabled = billCheck.recordset[0].inventory_enabled;
      const batchesOn = !!inventoryEnabled && !!billCheck.recordset[0].batch_tracking_enabled;
      const roundOffEnabled = !!billCheck.recordset[0].round_off_enabled;
      // GST off → tax ignored entirely, even for items with a leftover tax_rate.
      const gstEnabled = !!billCheck.recordset[0].gst_enabled;
      // Price / discount edits — see applyLineOverrides.
      const access = repriceAccess(req.user, billCheck.recordset[0].staff_can_edit_price !== false);
      const priceLists = access === 'lists'
        ? await loadPriceLists(transaction, req.user.business_id) : null;

      const { clause: itemClause2, bind: bindItems2 } = inParams(items.map((i) => i.item_id));
      const itemsData = await bindItems2(transaction.request())
        .input('business_id', sql.UniqueIdentifier, req.user.business_id)
        .query(`
          SELECT id, name, price, tax_rate, price_inclusive_tax, hsn_code, stock_quantity, low_stock_threshold
          FROM items
          WHERE id IN (${itemClause2}) AND business_id = @business_id AND is_active = 1
        `);
      const itemMap = {};
      for (const row of itemsData.recordset) itemMap[row.id] = row;

      const missingItems2 = items.filter((i) => !itemMap[i.item_id]);
      if (missingItems2.length > 0) {
        await transaction.rollback();
        return res.status(400).json({ error: `Item not found: ${missingItems2[0].item_id}` });
      }

      const variantMap = await loadVariantMap(transaction, req.user.business_id, items);
      const badVariant2 = items.find(
        (i) => i.variant_id && (!variantMap[i.variant_id] || variantMap[i.variant_id].item_id !== i.item_id),
      );
      if (badVariant2) {
        await transaction.rollback();
        return res.status(400).json({ error: `Variant not found: ${badVariant2.variant_id}` });
      }

      // A variant item must be billed with a size — never at its base price.
      const missingVariant2 = await findMissingVariantError(
        transaction, req.user.business_id, items);
      if (missingVariant2) {
        await transaction.rollback();
        return res.status(400).json({ error: missingVariant2 });
      }

      const recipeMap = await loadRecipeMap(transaction, req.user.business_id, items);

      const lineItems = items.map((i) => {
        const dbItem = itemMap[i.item_id];
        const variant = i.variant_id ? variantMap[i.variant_id] : null;
        const qty = parseFloat(i.quantity);
        // GST off → tax ignored entirely (rate treated as null, line tax 0).
        // Inclusive-priced items are converted to their net rate here.
        const { unitPrice: catalogNet, taxRate } = resolveNetPriceAndRate(dbItem, variant, gstEnabled);
        if (catalogNet == null) throw new PricelessLineError(dbItem.name);
        const { unitPrice, discount } = applyLineOverrides(
          i, catalogNet, qty, access, null,
          listNetsFor(priceLists, dbItem, variant, taxRate));
        const itemName = variant ? `${dbItem.name} (${variant.label})` : dbItem.name;
        const lineTax = taxRate ? qty * unitPrice * (taxRate / 100) : 0;
        return {
          item_id: dbItem.id,
          variant_id: variant ? variant.id : null,
          item_name: itemName,
          quantity: qty,
          unit_price: unitPrice,
          tax_rate: taxRate,
          hsn_code: dbItem.hsn_code || null,
          line_total: parseFloat((qty * unitPrice + lineTax).toFixed(2)),
          discount_amount: discount,
          // The cashier's batch pick (batches.js); NULL = oldest first.
          batch_id: preferredBatch(i.batch_id),
        };
      });

      const stockKey2 = (li) => li.variant_id || li.item_id;
      const requested2 = {};
      for (const li of lineItems) {
        requested2[stockKey2(li)] = (requested2[stockKey2(li)] || 0) + li.quantity;
      }
      if (inventoryEnabled) {
        const insufficient2 = checkInsufficientStock(lineItems, itemMap, variantMap, recipeMap);
        if (insufficient2.length > 0) {
          await transaction.rollback();
          return res.status(409).json({ error: 'Insufficient stock', items: insufficient2 });
        }
      }

      // One multi-row INSERT instead of one round trip per line — same
      // reasoning as the create-bill path above.
      if (lineItems.length > 0) {
        const insertReq2 = transaction.request()
          .input('bill_id', sql.UniqueIdentifier, req.params.id);
        const rows2 = lineItems.map((li, i) => {
          insertReq2
            .input(`item_id${i}`, sql.UniqueIdentifier, li.item_id)
            .input(`variant_id${i}`, sql.UniqueIdentifier, li.variant_id || null)
            .input(`item_name${i}`, sql.NVarChar(200), li.item_name)
            .input(`quantity${i}`, sql.Decimal(10, 2), li.quantity)
            .input(`unit_price${i}`, sql.Decimal(12, 4), li.unit_price)
            .input(`tax_rate${i}`, sql.Decimal(5, 2), li.tax_rate)
            .input(`hsn_code${i}`, sql.NVarChar(10), li.hsn_code || null)
            .input(`discount_amount${i}`, sql.Decimal(10, 2), li.discount_amount || 0)
            .input(`batch_id${i}`, sql.UniqueIdentifier, li.batch_id || null)
            .input(`line_total${i}`, sql.Decimal(10, 2), li.line_total);
          return `(@bill_id, @item_id${i}, @variant_id${i}, @item_name${i}, @quantity${i}, @unit_price${i}, @tax_rate${i}, @hsn_code${i}, @line_total${i}, @discount_amount${i}, @batch_id${i})`;
        });
        await insertReq2.query(`
          INSERT INTO bill_items (bill_id, item_id, variant_id, item_name, quantity, unit_price, tax_rate, hsn_code, line_total, discount_amount, batch_id)
          VALUES ${rows2.join(', ')}
        `);
      }

      // Recalculate totals from all bill_items. Discount applies to the NET
      // subtotal and tax is charged on the discounted net, so tax_amount is the
      // raw line tax scaled by discountedNet/subtotal (clamped so a discount can
      // never exceed the subtotal). total = subtotal + discounted tax, keeping
      // payable = total − discount reconciled. Uses the already-persisted
      // discount_amount and charges_amount (this path edits items only).
      await transaction.request()
        .input('id', sql.UniqueIdentifier, req.params.id)
        .query(`
          UPDATE b SET
            subtotal   = agg.sub,
            tax_amount = ROUND(agg.raw_tax * (agg.sub - agg.disc) / NULLIF(agg.sub, 0), 2),
            total      = agg.sub + ROUND(agg.raw_tax * (agg.sub - agg.disc) / NULLIF(agg.sub, 0), 2)
                         + b.charges_amount
          FROM bills b
          CROSS APPLY (
            SELECT
              CAST(SUM(bi.quantity * bi.unit_price) AS DECIMAL(18,4)) AS sub,
              CAST(SUM(bi.line_total - bi.quantity * bi.unit_price) AS DECIMAL(18,4)) AS raw_tax,
              CASE WHEN b.discount_amount >
                        CAST(SUM(bi.quantity * bi.unit_price) AS DECIMAL(18,4))
                   THEN CAST(SUM(bi.quantity * bi.unit_price) AS DECIMAL(18,4))
                   ELSE b.discount_amount END AS disc
            FROM bill_items bi WHERE bi.bill_id = @id
          ) agg
          WHERE b.id = @id
        `);

      // Re-derive round_off from the fresh total/discount so the final payable
      // stays reconciled after the edit. Off (0) when the business has rounding
      // disabled. ROUND(x,0) is round-half-up for the non-negative payable.
      await recomputeRoundOff(transaction, req.params.id, roundOffEnabled);

      // Atomic decrement — final concurrency guard.
      if (inventoryEnabled) {
        for (const li of lineItems) {
          const ok = await decrementLineStock(transaction, req.user.business_id, li, itemMap, variantMap, { billId: req.params.id });
          if (!ok) {
            await transaction.rollback();
            return res.status(409).json({
              error: 'Insufficient stock',
              items: [{ item_name: li.item_name, item_id: li.item_id, variant_id: li.variant_id }],
            });
          }
          const recipeOk = await decrementRecipe(transaction, li, recipeMap);
          if (!recipeOk) {
            await transaction.rollback();
            return res.status(409).json({
              error: 'Insufficient stock',
              items: [{ item_name: li.item_name, item_id: li.item_id }],
            });
          }
          // Which batches the stock came from (oldest first, or the pick).
          if (batchesOn) await batches.allocate(transaction, req.user.business_id, req.params.id, li);
        }
      }

      addedLineItems = lineItems;
      await snapshotBillCosts(transaction, req.user.business_id, req.params.id);
      const unprintedTable = await clearPrinted(transaction, req.params.id, req.user.business_id);
      if (send_kot === true) {
        kots = await issueKot(transaction, req.user.business_id, req.params.id,
          { userId: req.user.user_id, addOnly: true });
      }
      await transaction.commit();
      if (inventoryEnabled) broadcast(req.user.business_id, { type: 'stock' });
      if (unprintedTable) broadcast(req.user.business_id, { type: 'tables' });
      if (kots.length) broadcast(req.user.business_id, { type: 'kot' });

      // Collect targets that just crossed below their threshold, send one
      // notification. Handles variant lines via their own stock/threshold.
      if (inventoryEnabled) {
        (async () => {
          try {
            const lowItems = collectLowStock(lineItems, itemMap, variantMap, requested2);
            await sendLowStockNotification(pool, sql, req.user.business_id, lowItems);
          } catch (_) {}
        })();
      }
    } catch (err) {
      await transaction.rollback();
      throw err;
    }

    const bill = await fetchBill(req.params.id, req.user.business_id);

    // Real-time: dishes were added to an existing order — refresh the kitchen.
    if (bill && bill.status === 'draft' && addedLineItems.length > 0) {
      broadcast(req.user.business_id, { type: 'kitchen' });
    }

    audit.logBillItemsAdded(
      { user_id: req.user.user_id, user_name: req.user.name || null },
      { id: req.params.id, business_id: req.user.business_id, bill_number: bill.bill_number },
      addedLineItems,
    );

    return res.json({ ...bill, kots });
  } catch (err) {
    if (err instanceof PricelessLineError) {
      return res.status(400).json({ error: err.message });
    }
    logger.error({ err }, 'Add items error');
    return res.status(500).json({ error: 'Failed to add items' });
  }
});

// PUT /api/bills/:id/update-items — replace all items on a draft bill
router.put('/:id/update-items', requireAuth, async (req, res) => {
  const { items, customer_name, customer_phone, customer_address, customer_gstin, customer_birthday, customer_anniversary, supply_type, discount_amount, additional_charges, send_kot, cancel_reason } = req.body;

  if (!items || !Array.isArray(items) || items.length === 0) {
    return res.status(400).json({ error: 'items array is required' });
  }
  let kots = [];
  const qtyError = badQuantity(items);
  if (qtyError) return res.status(400).json({ error: qtyError });
  // Only overwrite a field when the key was actually sent, so callers that omit
  // them (e.g. the kitchen) never wipe existing details.
  const setCustomerName = Object.prototype.hasOwnProperty.call(req.body, 'customer_name');
  const setCustomerPhone = Object.prototype.hasOwnProperty.call(req.body, 'customer_phone');
  const setCustomerAddress = Object.prototype.hasOwnProperty.call(req.body, 'customer_address');
  const setCustomerGstin = Object.prototype.hasOwnProperty.call(req.body, 'customer_gstin');
  const setSupplyType = Object.prototype.hasOwnProperty.call(req.body, 'supply_type');
  let setDiscount = Object.prototype.hasOwnProperty.call(req.body, 'discount_amount');
  // additional_charges: sending the key replaces the whole list (an empty array
  // clears it); omitting it keeps whatever the draft already carries.
  const setCharges = Object.prototype.hasOwnProperty.call(req.body, 'additional_charges');
  const parsedCharges = setCharges ? parseAdditionalCharges(additional_charges) : null;
  if (parsedCharges && parsedCharges.error) {
    return res.status(400).json({ error: parsedCharges.error });
  }

  let previousLineItems = [];
  let replacementLineItems = [];

  try {
    await poolConnect;

    const priceList = await resolvePriceList(req);
    if (priceList.error) return res.status(400).json({ error: priceList.error });

    const transaction = pool.transaction();
    await transaction.begin();

    try {
      // Read bill status, inventory flag, and item data inside the transaction
      // so they are consistent with the stock updates that follow (no TOCTOU gap).
      const billCheck = await transaction.request()
        .input('id', sql.UniqueIdentifier, req.params.id)
        .input('business_id', sql.UniqueIdentifier, req.user.business_id)
        .query(`
          SELECT b.id, b.status, bs.inventory_enabled, bs.round_off_enabled, bs.gst_enabled, bs.staff_can_edit_price, bs.batch_tracking_enabled,
                 b.total - b.discount_amount + b.round_off AS payable
          FROM bills b
          JOIN businesses bs ON bs.id = b.business_id
          WHERE b.id = @id AND b.business_id = @business_id
        `);

      if (billCheck.recordset.length === 0) {
        await transaction.rollback();
        return res.status(404).json({ error: 'Bill not found' });
      }
      if (billCheck.recordset[0].status !== 'draft') {
        await transaction.rollback();
        return res.status(409).json({ error: 'Can only update items on a draft bill' });
      }
      const payableBefore = billCheck.recordset[0].payable;
      const inventoryEnabled = billCheck.recordset[0].inventory_enabled;
      const batchesOn = !!inventoryEnabled && !!billCheck.recordset[0].batch_tracking_enabled;
      const roundOffEnabled = !!billCheck.recordset[0].round_off_enabled;
      // GST off → tax ignored entirely, even for items with a leftover tax_rate.
      const gstEnabled = !!billCheck.recordset[0].gst_enabled;
      // Price / discount edits — see applyLineOverrides. A locked cashier keeps
      // the bill discount already on the draft and cannot change it.
      const access = repriceAccess(req.user, billCheck.recordset[0].staff_can_edit_price !== false);
      const priceLists = access === 'lists'
        ? await loadPriceLists(transaction, req.user.business_id) : null;
      if (access === 'lists') setDiscount = false;

      const { clause: itemClause3, bind: bindItems3 } = inParams(items.map((i) => i.item_id));
      const itemsData = await bindItems3(transaction.request())
        .input('business_id', sql.UniqueIdentifier, req.user.business_id)
        .query(`
          SELECT id, name, price, tax_rate, price_inclusive_tax, hsn_code, stock_quantity
          FROM items
          WHERE id IN (${itemClause3}) AND business_id = @business_id AND is_active = 1
        `);
      const itemMap = {};
      for (const row of itemsData.recordset) itemMap[row.id] = row;

      const missingItems3 = items.filter((i) => !itemMap[i.item_id]);
      if (missingItems3.length > 0) {
        await transaction.rollback();
        return res.status(400).json({ error: `Item not found: ${missingItems3[0].item_id}` });
      }

      const variantMap = await loadVariantMap(transaction, req.user.business_id, items);
      const badVariant3 = items.find(
        (i) => i.variant_id && (!variantMap[i.variant_id] || variantMap[i.variant_id].item_id !== i.item_id),
      );
      if (badVariant3) {
        await transaction.rollback();
        return res.status(400).json({ error: `Variant not found: ${badVariant3.variant_id}` });
      }

      // A variant item must be billed with a size — never at its base price.
      const missingVariant3 = await findMissingVariantError(
        transaction, req.user.business_id, items);
      if (missingVariant3) {
        await transaction.rollback();
        return res.status(400).json({ error: missingVariant3 });
      }

      const recipeMap = await loadRecipeMap(transaction, req.user.business_id, items);

      // Snapshot old items for audit + stock restore. Kitchen fields are read
      // too so a dish the kitchen already marked ready keeps that status when the
      // waiter edits the order (this endpoint replaces all lines, so without this
      // the checkboxes would reset — see the kitchen-status carry-over below).
      // Read before pricing so a waiter's edit can carry the cashier's per-line
      // price/discount over (see applyLineOverrides).
      const oldItemsResult = await transaction.request()
        .input('bill_id', sql.UniqueIdentifier, req.params.id)
        .query('SELECT item_id, variant_id, item_name, quantity, unit_price, discount_amount, kitchen_status, kitchen_done_at, stock_taken FROM bill_items WHERE bill_id = @bill_id');
      previousLineItems = oldItemsResult.recordset;

      // ponytail: first prior row per item+variant wins; a dish split across
      // rows with different overrides keeps only the first one's.
      const priorOverrides = {};
      for (const old of previousLineItems) {
        const k = `${old.item_id || ''}|${old.variant_id || ''}`;
        const q = parseFloat(old.quantity) || 0;
        const d = parseFloat(old.discount_amount) || 0;
        priorOverrides[k] ||= {
          price_override: parseFloat(old.unit_price) + (q > 0 ? d / q : 0),
          discount_amount: d,
        };
      }

      const lineItems = items.map((i) => {
        const dbItem = itemMap[i.item_id];
        const variant = i.variant_id ? variantMap[i.variant_id] : null;
        const qty = parseFloat(i.quantity);
        // GST off → tax ignored entirely (rate treated as null, line tax 0).
        // Inclusive-priced items are converted to their net rate here.
        const { unitPrice: catalogNet, taxRate } = resolveNetPriceAndRate(dbItem, variant, gstEnabled);
        if (catalogNet == null) throw new PricelessLineError(dbItem.name);
        const { unitPrice, discount } = applyLineOverrides(
          i, catalogNet, qty, access,
          priorOverrides[`${i.item_id || ''}|${i.variant_id || ''}`],
          listNetsFor(priceLists, dbItem, variant, taxRate));
        const itemName = variant ? `${dbItem.name} (${variant.label})` : dbItem.name;
        const lineTax = taxRate ? qty * unitPrice * (taxRate / 100) : 0;
        return {
          item_id: dbItem.id,
          variant_id: variant ? variant.id : null,
          item_name: itemName,
          quantity: qty,
          unit_price: unitPrice,
          tax_rate: taxRate,
          hsn_code: dbItem.hsn_code || null,
          line_total: parseFloat((qty * unitPrice + lineTax).toFixed(2)),
          discount_amount: discount,
          // The cashier's batch pick (batches.js); NULL = oldest first.
          batch_id: preferredBatch(i.batch_id),
        };
      });

      // No pre-check here, unlike the create path. This draft's OWN items are
      // still deducted from stock at this point and are only restored further
      // down, so checking the new quantities against current stock_quantity
      // rejects edits that are perfectly valid — an item whose draft consumed
      // all of its stock could not even have its quantity REDUCED. The guarded
      // decrement below runs after the restore and is the real check.

      // Build a per-dish pool of prior kitchen statuses keyed by identity
      // (item + variant + name). Each new line consumes one matching prior status
      // so an unchanged dish keeps "ready"; genuinely new dishes stay "pending".
      const kitchenPool = {};
      const dishKey = (li) => `${li.item_id || ''}|${li.variant_id || ''}|${li.item_name}`;
      for (const old of previousLineItems) {
        (kitchenPool[dishKey(old)] ||= []).push({
          kitchen_status: old.kitchen_status,
          kitchen_done_at: old.kitchen_done_at,
          quantity: parseFloat(old.quantity),
        });
      }
      const takeKitchenStatus = (li) => {
        const bucket = kitchenPool[dishKey(li)];
        if (bucket && bucket.length > 0) {
          const prev = bucket.shift();
          // If the waiter increased the quantity of an already-ready (or
          // delivered) dish, the extra portions still need cooking — send it
          // back to pending.
          if (['ready', 'delivered'].includes(prev.kitchen_status) &&
              parseFloat(li.quantity) > prev.quantity) {
            return { kitchen_status: 'pending', kitchen_done_at: null };
          }
          return { kitchen_status: prev.kitchen_status, kitchen_done_at: prev.kitchen_done_at };
        }
        return { kitchen_status: 'pending', kitchen_done_at: null };
      };

      // Give back what the old lines took from batches — always, so a shop
      // that switched batches off keeps a consistent history.
      await batches.returnBill(transaction, req.user.business_id, req.params.id);

      // Restore inventory for old items — increment is always safe, no guard needed.
      // restoreLineStock handles variants, plain items and recipes.
      if (inventoryEnabled) {
        // Online/QR lines never took stock (stock_taken 0): nothing to give back.
        for (const li of previousLineItems.filter((x) => (x.item_id || x.variant_id) && x.stock_taken !== false)) {
          await restoreLineStock(transaction, req.user.business_id, li, { billId: req.params.id, type: 'sale' });
        }
      }

      // Delete existing line items
      await transaction.request()
        .input('bill_id', sql.UniqueIdentifier, req.params.id)
        .query('DELETE FROM bill_items WHERE bill_id = @bill_id');

      // Insert new line items, carrying over the prior kitchen status for any
      // dish that already existed on the order. One multi-row INSERT instead
      // of one round trip per line — same reasoning as the create-bill path.
      if (lineItems.length > 0) {
        const insertReq3 = transaction.request()
          .input('bill_id', sql.UniqueIdentifier, req.params.id);
        const rows3 = lineItems.map((li, i) => {
          const k = takeKitchenStatus(li);
          insertReq3
            .input(`item_id${i}`, sql.UniqueIdentifier, li.item_id)
            .input(`variant_id${i}`, sql.UniqueIdentifier, li.variant_id || null)
            .input(`item_name${i}`, sql.NVarChar(200), li.item_name)
            .input(`quantity${i}`, sql.Decimal(10, 2), li.quantity)
            .input(`unit_price${i}`, sql.Decimal(12, 4), li.unit_price)
            .input(`tax_rate${i}`, sql.Decimal(5, 2), li.tax_rate)
            .input(`hsn_code${i}`, sql.NVarChar(10), li.hsn_code || null)
            .input(`discount_amount${i}`, sql.Decimal(10, 2), li.discount_amount || 0)
            .input(`batch_id${i}`, sql.UniqueIdentifier, li.batch_id || null)
            .input(`line_total${i}`, sql.Decimal(10, 2), li.line_total)
            .input(`kitchen_status${i}`, sql.NVarChar(20), k.kitchen_status)
            .input(`kitchen_done_at${i}`, sql.DateTime2, k.kitchen_done_at);
          return `(@bill_id, @item_id${i}, @variant_id${i}, @item_name${i}, @quantity${i}, @unit_price${i}, @tax_rate${i}, @hsn_code${i}, @line_total${i}, @discount_amount${i}, @batch_id${i}, @kitchen_status${i}, @kitchen_done_at${i})`;
        });
        await insertReq3.query(`
          INSERT INTO bill_items (bill_id, item_id, variant_id, item_name, quantity, unit_price, tax_rate, hsn_code, line_total, discount_amount, batch_id, kitchen_status, kitchen_done_at)
          VALUES ${rows3.join(', ')}
        `);
      }

      // Recalculate totals, and update customer/discount fields when supplied.
      // Discount applies to the NET subtotal; tax is charged on the discounted
      // net (bill-level: rawTax × discountedNet/subtotal). The effective discount
      // for the tax scaling is the one being set now (clamped to the net), or the
      // already-persisted one when the discount isn't part of this edit.
      const totalsReq = transaction.request()
        .input('id', sql.UniqueIdentifier, req.params.id);
      const extraSets = [];
      if (setCustomerName) {
        totalsReq.input('customer_name', sql.NVarChar(200), customer_name || null);
        extraSets.push('customer_name = @customer_name');
      }
      if (setCustomerPhone) {
        totalsReq.input('customer_phone', sql.NVarChar(20), customer_phone || null);
        extraSets.push('customer_phone = @customer_phone');
      }
      if (setCustomerAddress) {
        totalsReq.input('customer_address', sql.NVarChar(500), customerText(customer_address, 500));
        extraSets.push('customer_address = @customer_address');
      }
      if (setCustomerGstin) {
        totalsReq.input('customer_gstin', sql.NVarChar(15), customerText(customer_gstin, 15, true));
        extraSets.push('customer_gstin = @customer_gstin');
      }
      if (setSupplyType) {
        totalsReq.input('supply_type', sql.NVarChar(3), supplyType(supply_type));
        extraSets.push('supply_type = @supply_type');
      }
      if (setDiscount) {
        const discountAmount = Math.max(parseFloat(discount_amount) || 0, 0);
        totalsReq.input('discount_amount', sql.Decimal(10, 2), discountAmount);
        // Clamp the incoming discount to the NET subtotal (not gross line total).
        extraSets.push(
          'discount_amount = (SELECT CASE WHEN @discount_amount > SUM(quantity * unit_price) THEN SUM(quantity * unit_price) ELSE @discount_amount END FROM bill_items WHERE bill_id = @id)',
        );
      }
      if (setCharges) {
        totalsReq.input('charges_amount', sql.Decimal(10, 2), parsedCharges.chargesAmount);
        totalsReq.input('additional_charges', sql.NVarChar(sql.MAX),
          serializeCharges(parsedCharges.charges));
        extraSets.push('charges_amount = @charges_amount');
        extraSets.push('additional_charges = @additional_charges');
      }
      if (priceList.set) {
        totalsReq.input('price_list_id', sql.UniqueIdentifier, priceList.id);
        extraSets.push('price_list_id = @price_list_id');
      }
      // `disc` for the tax scaling: the new clamped discount when setting it,
      // otherwise the bill's current discount_amount. Both are clamped to net.
      const discExpr = setDiscount
        ? 'CASE WHEN @discount_amount > agg.sub THEN agg.sub ELSE @discount_amount END'
        : 'CASE WHEN b.discount_amount > agg.sub THEN agg.sub ELSE b.discount_amount END';
      // Charges are added on top of the taxed items (never taxed, never
      // discounted): the incoming sum when replacing them, else the stored one.
      const chargesExpr = setCharges ? '@charges_amount' : 'b.charges_amount';
      await totalsReq.query(`
          UPDATE b SET
            subtotal   = agg.sub,
            tax_amount = ROUND(agg.raw_tax * (agg.sub - (${discExpr})) / NULLIF(agg.sub, 0), 2),
            total      = agg.sub + ROUND(agg.raw_tax * (agg.sub - (${discExpr})) / NULLIF(agg.sub, 0), 2)
                         + ${chargesExpr}${extraSets.length ? ',\n            ' + extraSets.join(',\n            ') : ''}
          FROM bills b
          CROSS APPLY (
            SELECT
              CAST(SUM(bi.quantity * bi.unit_price) AS DECIMAL(18,4)) AS sub,
              CAST(SUM(bi.line_total - bi.quantity * bi.unit_price) AS DECIMAL(18,4)) AS raw_tax
            FROM bill_items bi WHERE bi.bill_id = @id
          ) agg
          WHERE b.id = @id
        `);

      // Re-derive round_off from the fresh total/discount so the final payable
      // stays reconciled after the edit.
      await recomputeRoundOff(transaction, req.params.id, roundOffEnabled);

      // Atomic decrement for new items — final concurrency guard.
      if (inventoryEnabled) {
        for (const li of lineItems) {
          const ok = await decrementLineStock(transaction, req.user.business_id, li, itemMap, variantMap, { billId: req.params.id });
          if (!ok) {
            await transaction.rollback();
            return res.status(409).json({
              error: 'Insufficient stock',
              items: [{ item_name: li.item_name, item_id: li.item_id, variant_id: li.variant_id }],
            });
          }
          const recipeOk = await decrementRecipe(transaction, li, recipeMap);
          if (!recipeOk) {
            await transaction.rollback();
            return res.status(409).json({
              error: 'Insufficient stock',
              items: [{ item_name: li.item_name, item_id: li.item_id }],
            });
          }
          // Which batches the stock came from (oldest first, or the pick).
          if (batchesOn) await batches.allocate(transaction, req.user.business_id, req.params.id, li);
        }
      }

      replacementLineItems = lineItems;
      await snapshotBillCosts(transaction, req.user.business_id, req.params.id);
      // The app re-sends the whole cart on every Hold and before every settle,
      // so only a changed amount un-prints the bill. The 'tables' broadcast
      // below covers a table this freed.
      await clearPrinted(transaction, req.params.id, req.user.business_id, payableBefore);
      // Held again from the order screen: the kitchen gets what changed — an
      // add-on for more, a cancel (with the waiter's reason) for less. The
      // settle path re-sends the cart without send_kot and tells it nothing.
      if (send_kot === true) {
        kots = await issueKot(transaction, req.user.business_id, req.params.id,
          { userId: req.user.user_id, reason: cancel_reason });
      }
      await transaction.commit();
      if (inventoryEnabled) broadcast(req.user.business_id, { type: 'stock' });
      if (kots.length) broadcast(req.user.business_id, { type: 'kot' });
    } catch (err) {
      await transaction.rollback();
      throw err;
    }

    const bill = await fetchBill(req.params.id, req.user.business_id);

    // After commit, not awaited — see customers.js. Uses the stored bill so a
    // name-only edit still knows the phone.
    if (setCustomerName || setCustomerPhone || setCustomerAddress || setCustomerGstin || customer_birthday || customer_anniversary) {
      upsertCustomer(req.user.business_id, bill.customer_phone, bill.customer_name,
        bill.customer_address, bill.customer_gstin,
        { birthday: customer_birthday, anniversary: customer_anniversary });
    }

    audit.logBillItemsUpdated(
      { user_id: req.user.user_id, user_name: req.user.name || null },
      { id: req.params.id, business_id: req.user.business_id, bill_number: bill.bill_number },
      previousLineItems,
      replacementLineItems,
    );

    // Real-time: items/customer changed on a draft — refresh kitchen and the
    // relevant list (tables for a table order, open-orders otherwise).
    broadcast(req.user.business_id, { type: 'kitchen' });
    broadcast(req.user.business_id, { type: bill.table_id ? 'tables' : 'drafts' });

    return res.json({ ...bill, kots });
  } catch (err) {
    if (err instanceof PricelessLineError) {
      return res.status(400).json({ error: err.message });
    }
    logger.error({ err }, 'Update items error');
    return res.status(500).json({ error: 'Failed to update items' });
  }
});

// DELETE /api/bills/:id — void (cashier or owner)
router.delete('/:id', requireAuth, cashierOrOwner, async (req, res) => {
  try {
    await poolConnect;

    const billResult = await pool.request()
      .input('id', sql.UniqueIdentifier, req.params.id)
      .input('business_id', sql.UniqueIdentifier, req.user.business_id)
      .query(`
        SELECT b.id, b.status, b.table_id, b.bill_number, b.total,
               b.credit_collected, bs.inventory_enabled,
               COALESCE(b.finalized_at, b.created_at) AS settled_at
        FROM bills b
        JOIN businesses bs ON bs.id = b.business_id
        WHERE b.id = @id AND b.business_id = @business_id
      `);

    if (billResult.recordset.length === 0) {
      return res.status(404).json({ error: 'Bill not found' });
    }
    const bill = billResult.recordset[0];

    // Quick pre-flight check before acquiring the transaction (saves round-trips
    // for the common case where a bill was already voided).
    if (bill.status === 'voided') {
      return res.status(409).json({ error: 'Bill is already voided' });
    }
    let kots = [];
    // Picked or typed in History's void dialog. A query param: the app sends
    // DELETE without a body. Optional, so older apps still void.
    const voidReason = String(req.query.reason || '').trim().slice(0, 200) || null;

    // A cashier may cancel any open order and correct today's sales; an older
    // settled bill is the owner's call. Without this a cashier could take the
    // cash for any past bill and void it quietly. "Today" is the shop's IST day.
    if (req.user.role !== 'owner' && bill.status === 'finalized' &&
        new Date(bill.settled_at) < dayRange(todayUtc()).start) {
      return res.status(403).json({ error: 'Only the owner can void a bill from an earlier day' });
    }

    const transaction = pool.transaction();
    await transaction.begin();
    try {
      // Atomic status flip — the WHERE clause is the true concurrency gate.
      // If two void requests race, only one will see rowsAffected = 1;
      // the other gets 0 and is rejected inside the transaction, preventing
      // any stock from being restored twice.
      const voidResult = await transaction.request()
        .input('id', sql.UniqueIdentifier, req.params.id)
        .input('void_reason', sql.NVarChar(200), voidReason)
        .query(`
          UPDATE bills SET status = 'voided', void_reason = @void_reason
          WHERE id = @id AND status != 'voided'
        `);

      if (voidResult.rowsAffected[0] === 0) {
        await transaction.rollback();
        return res.status(409).json({ error: 'Bill is already voided' });
      }

      // A bill that paid off old credit takes that money back with it: the old
      // bills owe it again (migration 051).
      if (Number(bill.credit_collected) > 0) {
        await reverseCollections(transaction, req.user.business_id, bill.id);
      }

      // Restore stock — only runs when the status flip above succeeded,
      // so it is impossible for stock to be restored more than once per bill.
      // Variant lines restore the variant's stock; plain lines the item's.
      await batches.returnBill(transaction, req.user.business_id, req.params.id);
      if (bill.inventory_enabled) {
        const lineItems = await transaction.request()
          .input('bill_id', sql.UniqueIdentifier, req.params.id)
          .query('SELECT item_id, variant_id, item_name, quantity FROM bill_items WHERE bill_id = @bill_id AND (item_id IS NOT NULL OR variant_id IS NOT NULL) AND stock_taken = 1');

        for (const li of lineItems.recordset) {
          await restoreLineStock(transaction, req.user.business_id, li, { billId: req.params.id, type: 'void' });
        }
      }

      // Free the table
      if (bill.table_id) {
        await transaction.request()
          .input('table_id', sql.UniqueIdentifier, bill.table_id)
          .input('business_id', sql.UniqueIdentifier, req.user.business_id)
          .query(`
            UPDATE tables SET status = 'empty'
            WHERE id = @table_id AND business_id = @business_id
          `);
      }

      // A held order cancelled while the kitchen has it: a cancel KOT takes
      // back everything sent, so nobody keeps cooking for an empty table.
      if (bill.status === 'draft') {
        kots = await issueKot(transaction, req.user.business_id, req.params.id, {
          userId: req.user.user_id,
          closing: true,
          reason: voidReason || (req.body && req.body.cancel_reason) || 'Order cancelled',
        });
      }

      await transaction.commit();
    } catch (err) {
      await transaction.rollback();
      throw err;
    }
    if (kots.length) broadcast(req.user.business_id, { type: 'kot' });

    loyalty.sweep(req.user.business_id);

    audit.logBillVoided(
      { user_id: req.user.user_id, user_name: req.user.name || null },
      { id: req.params.id, business_id: req.user.business_id, bill_number: bill.bill_number, total: bill.total, status: bill.status, void_reason: voidReason },
      [],
    );

    // Real-time: a voided order leaves the kitchen queue and frees its table /
    // drops off the open-orders list.
    broadcast(req.user.business_id, { type: 'kitchen' });
    broadcast(req.user.business_id, { type: bill.table_id ? 'tables' : 'drafts' });
    if (bill.inventory_enabled) broadcast(req.user.business_id, { type: 'stock' });

    // Owners hear about every void of a settled bill. Not awaited, never throws.
    if (bill.status === 'finalized') {
      sendBillVoidedNotification(pool, sql, req.user.business_id, {
        billNumber: stripBillPrefix(bill.bill_number),
        total: bill.total,
        voidedByUserId: req.user.user_id,
      });
    }

    return res.json({ success: true });
  } catch (err) {
    logger.error({ err }, 'Void bill error');
    return res.status(500).json({ error: 'Failed to void bill' });
  }
});

// POST /api/bills/send-whatsapp
// Sends a receipt link to the customer's WhatsApp.
// Body: { bill_id } — looks up the bill, builds the receipt URL, sends it.
router.post('/send-whatsapp', requireAuth, whatsappLimiter, async (req, res) => {
  const { bill_id } = req.body;

  if (!bill_id) {
    return res.status(400).json({ error: 'bill_id is required' });
  }

  try {
    await poolConnect;
    const row = await pool.request()
      .input('id',          sql.UniqueIdentifier, bill_id)
      .input('business_id', sql.UniqueIdentifier, req.user.business_id)
      .query(`
        SELECT b.receipt_token, b.customer_phone, b.bill_number, b.status,
               bs.name AS shop_name
        FROM bills b
        JOIN businesses bs ON bs.id = b.business_id
        WHERE b.id = @id AND b.business_id = @business_id
      `);

    if (row.recordset.length === 0) {
      return res.status(404).json({ error: 'Bill not found' });
    }

    const { receipt_token, customer_phone, bill_number, shop_name } = row.recordset[0];
    // Only a settled bill is sent — a draft's lines/total can still change.
    if (row.recordset[0].status !== 'finalized') {
      return res.status(400).json({ error: 'Only a settled bill can be sent' });
    }

    if (!customer_phone) {
      return res.status(400).json({ error: 'This bill has no customer phone number' });
    }
    if (!normalisePhone(customer_phone)) {
      return res.status(400).json({ error: 'Invalid customer phone number' });
    }

    const receiptUrl = `${RECEIPT_BASE}/receipt/${receipt_token}`;
    const result = await sendBillLink({
      phone:      customer_phone,
      shopName:   shop_name,
      billNumber: stripBillPrefix(bill_number),
      receiptUrl,
    });
    await logWhatsappSend({
      businessId: req.user.business_id, billId: bill_id, mode: 'api',
      status: result.sent ? 'sent' : result.skipped ? 'skipped' : 'failed',
      campaignId: result.campaignId, error: result.error,
    });

    if (result.sent) {
      return res.json({ success: true, campaign_id: result.campaignId });
    }
    if (result.skipped) {
      return res.json({ success: false, skipped: true, message: 'WhatsApp sending is disabled' });
    }
    return res.status(500).json({ error: result.error || 'Failed to send WhatsApp message' });
  } catch (err) {
    logger.error({ err }, 'send-whatsapp error');
    return res.status(500).json({ error: 'Failed to send WhatsApp message' });
  }
});

// GET /api/bills/:id/whatsapp-text
// Returns the normalised phone + a prefilled receipt message for opening the
// user's own WhatsApp (wa.me deep link) — no Business-API template needed.
// The receipt base URL and the message wording stay server-side (one source
// of truth), so the app just launches WhatsApp with what we return.
router.get('/:id/whatsapp-text', requireAuth, async (req, res) => {
  try {
    await poolConnect;
    const row = await pool.request()
      .input('id',          sql.UniqueIdentifier, req.params.id)
      .input('business_id', sql.UniqueIdentifier, req.user.business_id)
      .query(`
        SELECT b.receipt_token, b.customer_phone, b.bill_number, b.status,
               bs.name AS shop_name
        FROM bills b
        JOIN businesses bs ON bs.id = b.business_id
        WHERE b.id = @id AND b.business_id = @business_id
      `);

    if (row.recordset.length === 0) {
      return res.status(404).json({ error: 'Bill not found' });
    }

    const { receipt_token, customer_phone, bill_number, shop_name } = row.recordset[0];
    // Only a settled bill is sent — a draft's lines/total can still change.
    if (row.recordset[0].status !== 'finalized') {
      return res.status(400).json({ error: 'Only a settled bill can be sent' });
    }

    if (!customer_phone) {
      return res.status(400).json({ error: 'This bill has no customer phone number' });
    }
    const phone = normalisePhone(customer_phone);
    if (!phone) {
      return res.status(400).json({ error: 'Invalid customer phone number' });
    }

    const receiptUrl = `${RECEIPT_BASE}/receipt/${receipt_token}`;
    const message =
      `Your bill from ${shop_name} is ready!\n\n` +
      `Bill No: ${stripBillPrefix(bill_number)}\n` +
      `View your receipt here: ${receiptUrl}\n\n` +
      `Thank you for shopping with us!`;

    return res.json({ phone, message, receipt_url: receiptUrl });
  } catch (err) {
    logger.error({ err }, 'whatsapp-text error');
    return res.status(500).json({ error: 'Failed to build WhatsApp message' });
  }
});

// POST /api/bills/:id/whatsapp
// Single decision point for sending a receipt over WhatsApp. Reads the
// business's whatsapp_mode:
//   'api'      (paid) — backend sends the Business-API template itself and
//                       returns { mode:'api', sent:true }. On failure it
//                       reports the error (NO fallback — paid tier is API-only).
//   'deeplink' (free) — returns { mode:'deeplink', phone, message } so the app
//                       opens the cashier's own WhatsApp with a prefilled text.
router.post('/:id/whatsapp', requireAuth, whatsappLimiter, async (req, res) => {
  try {
    await poolConnect;
    const row = await pool.request()
      .input('id',          sql.UniqueIdentifier, req.params.id)
      .input('business_id', sql.UniqueIdentifier, req.user.business_id)
      .query(`
        SELECT b.receipt_token, b.customer_phone, b.customer_name, b.bill_number, b.status,
               bs.name AS shop_name, bs.whatsapp_mode
        FROM bills b
        JOIN businesses bs ON bs.id = b.business_id
        WHERE b.id = @id AND b.business_id = @business_id
      `);

    if (row.recordset.length === 0) {
      return res.status(404).json({ error: 'Bill not found' });
    }

    const { receipt_token, bill_number, shop_name, whatsapp_mode } = row.recordset[0];
    let { customer_phone } = row.recordset[0];
    // Only a settled bill is sent — a draft's lines/total can still change.
    if (row.recordset[0].status !== 'finalized') {
      return res.status(400).json({ error: 'Only a settled bill can be sent' });
    }

    // A bill settled without a number (re-sent from History): the cashier types
    // one in now. Saved on the bill so the next send/receipt already has it.
    // Ignored when the bill has a phone — this only fills a gap.
    if (!customer_phone && req.body && req.body.phone != null) {
      const typed = String(req.body.phone).trim();
      if (!isIndianMobile(typed)) {
        return res.status(400).json({ error: 'Customer phone must be 10 digits' });
      }
      await pool.request()
        .input('id',          sql.UniqueIdentifier, req.params.id)
        .input('business_id', sql.UniqueIdentifier, req.user.business_id)
        .input('phone',       sql.NVarChar(20),     typed)
        .query(`UPDATE bills SET customer_phone = @phone
                WHERE id = @id AND business_id = @business_id AND customer_phone IS NULL`);
      customer_phone = typed;
      upsertCustomer(req.user.business_id, typed, row.recordset[0].customer_name);
    }

    if (!customer_phone) {
      return res.status(400).json({ error: 'This bill has no customer phone number' });
    }
    const phone = normalisePhone(customer_phone);
    if (!phone) {
      return res.status(400).json({ error: 'Invalid customer phone number' });
    }

    // The sending device's paper size (kept on the device, not the business):
    // A4/A5 links to the invoice layout that device prints.
    const paper = ['a4', 'a5'].includes(req.body && req.body.paper) ? req.body.paper : null;
    const receiptUrl = `${RECEIPT_BASE}/receipt/${receipt_token}${paper ? `?p=${paper}` : ''}`;
    const displayNumber = stripBillPrefix(bill_number);
    const message =
      `Your bill from ${shop_name} is ready!\n\n` +
      `Bill No: ${displayNumber}\n` +
      `View your receipt here: ${receiptUrl}\n\n` +
      `Thank you for shopping with us!`;

    const out = await sendReceiptLink({
      whatsappMode: whatsapp_mode,
      phone: customer_phone,
      shopName: shop_name,
      billNumber: displayNumber,
      receiptUrl,
      message,
      businessId: req.user.business_id,
      billId: req.params.id,
    });
    return res.status(out.status).json(out.body);
  } catch (err) {
    logger.error({ err }, 'whatsapp send error');
    return res.status(500).json({ error: 'Failed to send WhatsApp message' });
  }
});

// Receipt page — see routes/receipt.js (mounted at /receipt in server.js)

// ---------------------------------------------------------------------------
// Sales returns — credit notes (migration 082)
//
// A customer brings back some items, or part of a quantity, from a settled
// bill. The return is valued at the bill's own prices and discount, with GST
// at each line's rate (CGST/SGST = halves, as on the bill). Stock and batch
// quantities come back; "credit" takes it off what a credit bill still owes;
// reports and GST returns are net of it (routes/reports.js).
// ---------------------------------------------------------------------------

const RETURN_MODES = ['cash', 'upi', 'card', 'other', 'credit'];
const RETURN_UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const cents2 = (n) => Math.round((Number(n) || 0) * 100) / 100;

/** A bill's credit notes, each with its lines, oldest first. */
async function fetchReturns(request, businessId, billId) {
  const r = await request
    .input('business_id', sql.UniqueIdentifier, businessId)
    .input('bill_id', sql.UniqueIdentifier, billId)
    .query(`SELECT sr.id, sr.return_number, sr.returned_at, sr.reason, sr.refund_mode,
                   sr.subtotal, sr.tax_amount, sr.total, u.name AS created_by_name,
                   sri.bill_item_id, sri.item_name, sri.quantity, sri.unit_price,
                   sri.tax_rate, sri.hsn_code, sri.net_amount, sri.tax_amount AS line_tax
            FROM sales_returns sr
            JOIN sales_return_items sri ON sri.return_id = sr.id
            LEFT JOIN users u ON u.id = sr.created_by_user_id
            WHERE sr.business_id = @business_id AND sr.bill_id = @bill_id
            ORDER BY sr.return_seq, sri.item_name`);
  const byId = new Map();
  for (const row of r.recordset) {
    const key = String(row.id).toLowerCase();
    if (!byId.has(key)) {
      byId.set(key, {
        id: row.id,
        return_number: row.return_number,
        returned_at: row.returned_at,
        reason: row.reason ?? null,
        refund_mode: row.refund_mode,
        subtotal: Number(row.subtotal),
        tax_amount: Number(row.tax_amount),
        total: Number(row.total),
        created_by_name: row.created_by_name ?? null,
        items: [],
      });
    }
    byId.get(key).items.push({
      bill_item_id: row.bill_item_id,
      item_name: row.item_name,
      quantity: Number(row.quantity),
      unit_price: Number(row.unit_price),
      tax_rate: row.tax_rate != null ? Number(row.tax_rate) : null,
      hsn_code: row.hsn_code ?? null,
      net_amount: Number(row.net_amount),
      tax_amount: Number(row.line_tax),
    });
  }
  return [...byId.values()];
}

// GET /api/bills/:id/returns — the bill's credit notes.
router.get('/:id/returns', requireAuth, async (req, res) => {
  if (!RETURN_UUID.test(req.params.id)) return res.status(404).json({ error: 'Bill not found' });
  try {
    await poolConnect;
    return res.json(await fetchReturns(pool.request(), req.user.business_id, req.params.id));
  } catch (err) {
    logger.error({ err }, 'List returns error');
    return res.status(500).json({ error: 'Failed to load returns' });
  }
});

// POST /api/bills/:id/returns — body { lines: [{ bill_item_id, quantity }],
// refund_mode, reason? }. Settled bills only.
router.post('/:id/returns', requireAuth, cashierOrOwner, async (req, res) => {
  const { lines, refund_mode: refundMode, reason } = req.body || {};
  if (!RETURN_UUID.test(req.params.id)) return res.status(404).json({ error: 'Bill not found' });
  if (!Array.isArray(lines) || lines.length === 0) {
    return res.status(400).json({ error: 'Choose at least one item to return' });
  }
  if (!RETURN_MODES.includes(refundMode)) {
    return res.status(400).json({ error: `Refund mode must be one of: ${RETURN_MODES.join(', ')}` });
  }
  // One entry per bill line (a line sent twice adds up).
  const wanted = new Map();
  for (const l of lines) {
    const id = String(l && l.bill_item_id || '');
    const qty = Number(l && l.quantity);
    if (!RETURN_UUID.test(id) || !(qty > 0)) {
      return res.status(400).json({ error: 'Each return line needs an item and a quantity above 0' });
    }
    wanted.set(id.toLowerCase(), (wanted.get(id.toLowerCase()) || 0) + qty);
  }
  const businessId = req.user.business_id;
  const billId = req.params.id;
  try {
    await poolConnect;
    const tx = pool.transaction();
    await tx.begin();
    const fail = async (status, error) => {
      await tx.rollback();
      return res.status(status).json({ error });
    };
    try {
      // The bill, locked: two returns of one bill queue rather than both
      // returning the same last unit.
      const bill = (await tx.request()
        .input('id', sql.UniqueIdentifier, billId)
        .input('business_id', sql.UniqueIdentifier, businessId)
        .query(`SELECT b.id, b.status, b.subtotal, b.discount_amount, b.tax_amount,
                       b.payment_status, bs.inventory_enabled
                FROM bills b WITH (UPDLOCK, ROWLOCK)
                JOIN businesses bs ON bs.id = b.business_id
                WHERE b.id = @id AND b.business_id = @business_id`)).recordset[0];
      if (!bill) return fail(404, 'Bill not found');
      if (bill.status !== 'finalized') return fail(409, 'Only a settled bill can take a return');

      const billLines = (await tx.request()
        .input('bill_id', sql.UniqueIdentifier, billId)
        .query(`SELECT bi.id, bi.item_id, bi.variant_id, bi.item_name, bi.quantity,
                       bi.unit_price, bi.tax_rate, bi.hsn_code, bi.unit_cost, bi.stock_taken,
                       (SELECT ISNULL(SUM(sri.quantity), 0) FROM sales_return_items sri
                        WHERE sri.bill_item_id = bi.id) AS returned
                FROM bill_items bi WHERE bi.bill_id = @bill_id`)).recordset;
      const byId = new Map(billLines.map((l) => [String(l.id).toLowerCase(), l]));

      // The bill's own prices: the line net rate, less its share of the
      // bill discount; GST at the line's rate when the bill charged GST.
      const subtotalBill = Number(bill.subtotal) || 0;
      const ratio = subtotalBill > 0 ? (subtotalBill - (Number(bill.discount_amount) || 0)) / subtotalBill : 1;
      const taxed = Number(bill.tax_amount) > 0;
      const out = [];
      for (const [id, qty] of wanted) {
        const l = byId.get(id);
        if (!l) return fail(400, 'That item is not on this bill');
        const left = Number(l.quantity) - Number(l.returned);
        if (qty > left + 0.001) {
          return fail(400, `${l.item_name}: only ${cents2(left)} can be returned`);
        }
        const net = cents2(qty * Number(l.unit_price) * ratio);
        const tax = taxed && l.tax_rate ? cents2(net * Number(l.tax_rate) / 100) : 0;
        out.push({ l, qty, net, tax });
      }
      const subtotal = cents2(out.reduce((s, o) => s + o.net, 0));
      const taxAmount = cents2(out.reduce((s, o) => s + o.tax, 0));
      const total = cents2(subtotal + taxAmount);

      // "Credit": taken off what this credit bill still owes.
      if (refundMode === 'credit') {
        if (bill.payment_status !== 'unpaid') {
          return fail(400, 'Nothing is owing on this bill; refund it another way');
        }
        const due = Number((await tx.request()
          .input('id', sql.UniqueIdentifier, billId)
          .query(`SELECT ${DUE} AS due FROM bills b WHERE b.id = @id`)).recordset[0]?.due) || 0;
        if (total > due + 0.01) {
          return fail(400, `Only Rs. ${cents2(due).toFixed(2)} is owing on this bill; refund the rest another way`);
        }
      }

      // CN-0001, numbered per business; HOLDLOCK keeps two from sharing one.
      const seq = (await tx.request()
        .input('business_id', sql.UniqueIdentifier, businessId)
        .query(`SELECT ISNULL(MAX(return_seq), 0) + 1 AS seq
                FROM sales_returns WITH (UPDLOCK, HOLDLOCK)
                WHERE business_id = @business_id`)).recordset[0].seq;
      const returnNumber = `CN-${String(seq).padStart(4, '0')}`;
      const ins = await tx.request()
        .input('business_id', sql.UniqueIdentifier, businessId)
        .input('bill_id', sql.UniqueIdentifier, billId)
        .input('return_seq', sql.Int, seq)
        .input('return_number', sql.NVarChar(30), returnNumber)
        .input('reason', sql.NVarChar(200), reason ? String(reason).trim().slice(0, 200) || null : null)
        .input('refund_mode', sql.NVarChar(20), refundMode)
        .input('subtotal', sql.Decimal(12, 2), subtotal)
        .input('tax_amount', sql.Decimal(12, 2), taxAmount)
        .input('total', sql.Decimal(12, 2), total)
        .input('created_by_user_id', sql.UniqueIdentifier, req.user.user_id)
        .query(`INSERT INTO sales_returns (business_id, bill_id, return_seq, return_number,
                  reason, refund_mode, subtotal, tax_amount, total, created_by_user_id)
                OUTPUT INSERTED.id
                VALUES (@business_id, @bill_id, @return_seq, @return_number,
                  @reason, @refund_mode, @subtotal, @tax_amount, @total, @created_by_user_id)`);
      const returnId = ins.recordset[0].id;

      for (const { l, qty, net, tax } of out) {
        await tx.request()
          .input('return_id', sql.UniqueIdentifier, returnId)
          .input('bill_item_id', sql.UniqueIdentifier, l.id)
          .input('item_id', sql.UniqueIdentifier, l.item_id || null)
          .input('variant_id', sql.UniqueIdentifier, l.variant_id || null)
          .input('item_name', sql.NVarChar(200), l.item_name)
          .input('quantity', sql.Decimal(10, 2), qty)
          .input('unit_price', sql.Decimal(12, 4), l.unit_price)
          .input('tax_rate', sql.Decimal(5, 2), l.tax_rate)
          .input('hsn_code', sql.NVarChar(10), l.hsn_code || null)
          .input('net_amount', sql.Decimal(12, 2), net)
          .input('tax_amount', sql.Decimal(12, 2), tax)
          .input('unit_cost', sql.Decimal(12, 4), l.unit_cost)
          .query(`INSERT INTO sales_return_items (return_id, bill_item_id, item_id, variant_id,
                    item_name, quantity, unit_price, tax_rate, hsn_code, net_amount, tax_amount, unit_cost)
                  VALUES (@return_id, @bill_item_id, @item_id, @variant_id,
                    @item_name, @quantity, @unit_price, @tax_rate, @hsn_code, @net_amount, @tax_amount, @unit_cost)`);
        // The goods come back on the shelf — only if the sale took them off.
        if (bill.inventory_enabled && l.stock_taken !== false && (l.item_id || l.variant_id)) {
          const li = { item_id: l.item_id, variant_id: l.variant_id, quantity: qty };
          await restoreLineStock(tx, businessId, li, { billId, type: 'return' });
          await batches.returnPart(tx, businessId, billId, li, qty);
        }
        // Fully returned: its warranty goes too.
        if (Number(l.returned) + qty >= Number(l.quantity) - 0.001) {
          await tx.request()
            .input('bill_item_id', sql.UniqueIdentifier, l.id)
            .input('business_id', sql.UniqueIdentifier, businessId)
            .query('DELETE FROM warranties WHERE bill_item_id = @bill_item_id AND business_id = @business_id');
        }
      }

      // Credit taken off a credit bill can settle it.
      if (refundMode === 'credit') {
        await tx.request()
          .input('id', sql.UniqueIdentifier, billId)
          .query(`UPDATE b SET b.payment_status = 'paid', b.settled_at = GETUTCDATE()
                  FROM bills b
                  WHERE b.id = @id AND b.payment_status = 'unpaid' AND ${DUE} <= 0.004`);
      }

      await tx.commit();
      if (bill.inventory_enabled) broadcast(businessId, { type: 'stock' });
      const all = await fetchReturns(pool.request(), businessId, billId);
      return res.status(201).json(all.find((x) => String(x.id).toLowerCase() === String(returnId).toLowerCase()));
    } catch (err) {
      try { await tx.rollback(); } catch (_) {}
      throw err;
    }
  } catch (err) {
    logger.error({ err }, 'Create return error');
    return res.status(500).json({ error: 'Failed to save the return' });
  }
});

// DELETE /api/bills/:id/returns/:returnId — undo a return made by mistake.
// Owner only, and only on the day it was made. The stock goes back out (409
// when it has already been sold again) and a credit refund owes again.
router.delete('/:id/returns/:returnId', requireAuth, async (req, res) => {
  if (req.user.role !== 'owner') {
    return res.status(403).json({ error: 'Only the owner can undo a return' });
  }
  if (!RETURN_UUID.test(req.params.id) || !RETURN_UUID.test(req.params.returnId)) {
    return res.status(404).json({ error: 'Return not found' });
  }
  const businessId = req.user.business_id;
  const billId = req.params.id;
  try {
    await poolConnect;
    const tx = pool.transaction();
    await tx.begin();
    const fail = async (status, error) => {
      await tx.rollback();
      return res.status(status).json({ error });
    };
    try {
      const ret = (await tx.request()
        .input('id', sql.UniqueIdentifier, req.params.returnId)
        .input('bill_id', sql.UniqueIdentifier, billId)
        .input('business_id', sql.UniqueIdentifier, businessId)
        .query(`SELECT sr.id, sr.returned_at, sr.refund_mode, bs.inventory_enabled, bs.batch_tracking_enabled
                FROM sales_returns sr WITH (UPDLOCK)
                JOIN businesses bs ON bs.id = sr.business_id
                WHERE sr.id = @id AND sr.bill_id = @bill_id AND sr.business_id = @business_id`)).recordset[0];
      if (!ret) return fail(404, 'Return not found');
      if (new Date(ret.returned_at) < dayRange(todayUtc()).start) {
        return fail(409, "Only today's returns can be undone");
      }
      const items = (await tx.request()
        .input('return_id', sql.UniqueIdentifier, ret.id)
        .query(`SELECT sri.item_id, sri.variant_id, sri.item_name, sri.quantity, bi.stock_taken
                FROM sales_return_items sri
                JOIN bill_items bi ON bi.id = sri.bill_item_id
                WHERE sri.return_id = @return_id`)).recordset;
      if (ret.inventory_enabled) {
        const recipeMap = await loadRecipeMap(tx, businessId, items.filter((i) => i.item_id));
        for (const it of items) {
          if (it.stock_taken === false || !(it.item_id || it.variant_id)) continue;
          const li = { item_id: it.item_id, variant_id: it.variant_id, item_name: it.item_name, quantity: Number(it.quantity) };
          const item = (await tx.request().input('id', sql.UniqueIdentifier, li.item_id)
            .query('SELECT id, stock_quantity FROM items WHERE id = @id')).recordset[0];
          const variant = li.variant_id ? (await tx.request().input('id', sql.UniqueIdentifier, li.variant_id)
            .query('SELECT id, stock_quantity FROM item_variants WHERE id = @id')).recordset[0] : null;
          const ok = await decrementLineStock(tx, businessId, li,
            { [li.item_id]: item || { stock_quantity: null } },
            li.variant_id ? { [li.variant_id]: variant } : {}, { billId })
            && await decrementRecipe(tx, li, recipeMap);
          if (!ok) return fail(409, `${it.item_name}: not enough stock left to undo the return`);
          if (ret.batch_tracking_enabled) await batches.allocate(tx, businessId, billId, li);
        }
      }
      await tx.request()
        .input('id', sql.UniqueIdentifier, ret.id)
        .query('DELETE FROM sales_returns WHERE id = @id');
      // A credit refund undone: the bill owes again.
      if (ret.refund_mode === 'credit') {
        await tx.request()
          .input('id', sql.UniqueIdentifier, billId)
          .query(`UPDATE b SET b.payment_status = 'unpaid', b.settled_at = NULL
                  FROM bills b
                  WHERE b.id = @id AND b.payment_status = 'paid' AND ${DUE} > 0.004`);
      }
      await tx.commit();
      if (ret.inventory_enabled) broadcast(businessId, { type: 'stock' });
      return res.json({ ok: true });
    } catch (err) {
      try { await tx.rollback(); } catch (_) {}
      throw err;
    }
  } catch (err) {
    logger.error({ err }, 'Undo return error');
    return res.status(500).json({ error: 'Failed to undo the return' });
  }
});

module.exports = router;
