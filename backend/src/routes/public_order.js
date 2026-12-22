'use strict';
// =============================================================================
// Public customer self-ordering by table QR code.  Mounted at /order — NO staff
// auth.  A permanent QR sticker on each table encodes an unguessable qr_token.
//
//   GET  /order/:qrToken               -> customer menu HTML page (no app)
//   GET  /order/:qrToken/menu          -> JSON menu (items + variants + images)
//   GET  /order/:qrToken/current       -> the diner's running order on this table
//   POST /order/:qrToken/send-otp      -> WhatsApp OTP to verify the phone
//   POST /order/:qrToken/verify-otp    -> returns a short-lived ORDER TOKEN
//   POST /order/:qrToken               -> place an order (needs order token)
//
// Identity: the OTP-verified phone is the diner. verify-otp returns a JWT
// (typ:'order') bound to phone+table+business, valid for the length of a meal.
// Re-scanning reuses that token, so "add more items" needs no second OTP until
// it expires or the bill is paid.  Orders merge onto the table's one open draft.
//
// Security notes:
//   * qr_token is long + random, so a customer cannot edit the URL to reach
//     another table.
//   * prices are ALWAYS recomputed server-side from items/item_variants — the
//     client price is never trusted.
//   * item images are exposed here ONLY (never on the staff /api/items route).
//   * geolocation gate is provisioned in the schema but intentionally NOT
//     enforced yet.
// =============================================================================

const express = require('express');
const jwt = require('jsonwebtoken');
const crypto = require('crypto');
const rateLimit = require('express-rate-limit');
const path = require('path');
const fs = require('fs');
const { pool, poolConnect, sql } = require('../db');
const logger = require('../logger');
const { broadcast } = require('../realtime');
const { sendOtp, verifyOtp, normalisePhone } = require('../whatsapp');
const { cleanLines, priceLines } = require('../menuPricing');
const { upsertCustomer } = require('../customers');
const { draftBillNumber, nextOrderNo } = require('../billNumber');
const { issueKot } = require('../kots');
const { publicTokenSecret } = require('../auth');
const { sendTableOrderNotification, sendKitchenNotification } = require('../fcm');
const { otpSendLimiter, otpPhoneDailyLimiter, otpVerifyLimiter, publicPageLimiter: orderLimiter } = require('../middleware/rateLimiter');

const router = express.Router();

// The customer menu HTML shell, shipped with the code (survives CI deploys).
const ORDER_PAGE_PATH = path.join(__dirname, '..', 'static', 'order', 'index.html');
// Log at boot whether the page is present + its size, so a bad deploy is obvious
// in the logs instead of surfacing as a mysterious 404 per request.
try {
  const st = fs.statSync(ORDER_PAGE_PATH);
  logger.info({ path: ORDER_PAGE_PATH, bytes: st.size }, 'order page shell found');
} catch (e) {
  logger.error({ path: ORDER_PAGE_PATH, err: e.message }, 'order page shell MISSING at boot');
}

// Distinct from the staff access-token key — see publicTokenSecret in src/auth.js.
const ORDER_SECRET = publicTokenSecret('order');
const ORDER_TOKEN_TTL = '4h';            // roughly the length of a dine-in visit

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

// Resolve a qr_token to its table + business, only when self-ordering is on.
// Returns null when the token is unknown or the shop has the feature disabled.
async function resolveTable(qrToken) {
  await poolConnect;
  const result = await pool.request()
    .input('qr_token', sql.NVarChar(32), qrToken)
    .query(`
      SELECT t.id AS table_id, t.table_number, t.business_id, t.status AS table_status,
             bs.name AS shop_name, bs.logo_url, bs.self_order_enabled
      FROM tables t
      JOIN businesses bs ON bs.id = t.business_id
      WHERE t.qr_token = @qr_token
    `);
  if (result.recordset.length === 0) return null;
  const row = result.recordset[0];
  if (!row.self_order_enabled) return null;
  return row;
}

const round2 = (n) => +(Number(n) || 0).toFixed(2);

// Public receipt token for the bill (same scheme as the POS bills route):
// 16 URL-safe base62 chars, unguessable.
function generateReceiptToken() {
  return crypto.randomBytes(12).toString('base64url').slice(0, 16);
}

function signOrderToken({ phone, tableId, businessId }) {
  return jwt.sign(
    { typ: 'order', phone, table_id: tableId, business_id: businessId },
    ORDER_SECRET,
    { expiresIn: ORDER_TOKEN_TTL },
  );
}

// Verify an order token and confirm it was minted for THIS table. Returns the
// decoded payload or null.
function verifyOrderToken(token, tableId) {
  try {
    const p = jwt.verify(token || '', ORDER_SECRET);
    if (p.typ !== 'order' || p.table_id !== tableId) return null;
    return p;
  } catch (_) {
    return null;
  }
}

function readBearer(req) {
  const h = req.headers.authorization || '';
  return h.startsWith('Bearer ') ? h.slice(7) : null;
}

// Find the table's current open draft bill, or null. Includes customer_phone so
// callers can tell whether an incoming order belongs to the same diner.
async function findOpenDraft(request, businessId, tableId) {
  const r = await request
    .input('business_id', sql.UniqueIdentifier, businessId)
    .input('table_id', sql.UniqueIdentifier, tableId)
    .query(`
      SELECT TOP 1 id, bill_number, order_no, customer_phone, printed_at
      FROM bills
      WHERE business_id = @business_id AND table_id = @table_id AND status = 'draft'
      ORDER BY created_at DESC
    `);
  return r.recordset[0] || null;
}

// Has the order token already produced a bill that is now FINALIZED? Enforces
// "one OTP = one bill": a bill on this table for this diner's phone, created at
// or after the token was issued (iat), whose status is no longer 'draft'. If so
// the token is spent and the diner must re-verify to start a new bill.
async function tokenAlreadyBilled(businessId, tableId, payload) {
  if (!payload || !payload.iat) return false;
  // JWT iat is seconds since epoch; bills.created_at is a UTC datetime.
  const issuedAt = new Date(payload.iat * 1000);
  const r = await pool.request()
    .input('business_id', sql.UniqueIdentifier, businessId)
    .input('table_id', sql.UniqueIdentifier, tableId)
    .input('phone', sql.NVarChar(20), payload.phone)
    .input('issued_at', sql.DateTime2, issuedAt)
    .query(`
      SELECT TOP 1 id
      FROM bills
      WHERE business_id = @business_id AND table_id = @table_id
        AND customer_phone = @phone
        AND status = 'finalized'
        AND created_at >= DATEADD(minute, -1, @issued_at)
    `);
  return r.recordset.length > 0;
}

// ---------------------------------------------------------------------------
// GET /order/:qrToken  — serve the customer menu page (static HTML shell)
// ---------------------------------------------------------------------------
router.get('/:qrToken', orderLimiter, async (req, res) => {
  // The page is a static shell; it fetches /menu and /current with JS. We still
  // validate the token here so an invalid QR shows a friendly page, not a blank.
  try {
    const table = await resolveTable(req.params.qrToken);
    if (!table) {
      return res
        .status(404)
        .send('<!doctype html><meta charset="utf-8"><body style="font-family:sans-serif;text-align:center;padding:3rem"><h2>Menu not available</h2><p>This QR code is invalid, expired, or online ordering is turned off for this restaurant.</p></body>');
    }
    // Served from src/static (tracked + deployed with the code), NOT public/ —
    // the landing-page CI build empties public/ (Vite emptyOutDir), which would
    // otherwise wipe this page on every deploy. See src/static/order/index.html.
    //
    // Read + send the bytes ourselves instead of res.sendFile: under iisnode,
    // sendFile's internal `send` can 404 on a file that exists (path/stat quirks
    // via the named-pipe FS), and it swallows the real error. fs.readFile gives
    // us the true errno and a reliable send.
    return fs.readFile(ORDER_PAGE_PATH, (err, buf) => {
      if (err) {
        logger.error({ err, path: ORDER_PAGE_PATH }, 'Order page file read failed');
        return res.status(500).send('Menu page is temporarily unavailable.');
      }
      res.set('Content-Type', 'text/html; charset=utf-8');
      res.set('Cache-Control', 'no-cache');
      return res.send(buf);
    });
  } catch (err) {
    logger.error({ err }, 'Serve order page error');
    return res.status(500).send('Something went wrong.');
  }
});

// ---------------------------------------------------------------------------
// GET /order/:qrToken/menu  — JSON menu with variants and customer-only images
// ---------------------------------------------------------------------------
router.get('/:qrToken/menu', orderLimiter, async (req, res) => {
  try {
    const table = await resolveTable(req.params.qrToken);
    if (!table) return res.status(404).json({ error: 'Menu not available' });

    const itemsResult = await pool.request()
      .input('business_id', sql.UniqueIdentifier, table.business_id)
      // Best sellers first, then by name — the order the billing screen lists
      // a category in (items_provider.dart _sorted). The page groups by
      // category itself and keeps this order inside each one.
      .query(`
        SELECT i.id, i.name, i.major_category, i.category, i.price, i.tax_rate, i.image_url
        FROM items i
        LEFT JOIN (
          SELECT bi.item_id, SUM(bi.quantity) AS sold
          FROM bill_items bi
          JOIN bills bl ON bl.id = bi.bill_id
          WHERE bl.business_id = @business_id AND bl.status = 'finalized' AND bi.item_id IS NOT NULL
          GROUP BY bi.item_id
        ) ts ON ts.item_id = i.id
        WHERE i.business_id = @business_id AND i.is_active = 1
        ORDER BY CASE WHEN ts.sold IS NULL THEN 1 ELSE 0 END, ts.sold DESC, i.name ASC
      `);

    const items = itemsResult.recordset;
    if (items.length > 0) {
      const ids = items.map((_, i) => `@p${i}`);
      const vReq = pool.request();
      items.forEach((it, i) => vReq.input(`p${i}`, sql.UniqueIdentifier, it.id));
      const vResult = await vReq.query(`
        SELECT id, item_id, label, price, sort_order
        FROM item_variants
        WHERE item_id IN (${ids.join(',')}) AND is_active = 1
        ORDER BY sort_order ASC, label ASC
      `);
      const byItem = {};
      for (const v of vResult.recordset) (byItem[v.item_id] ||= []).push(v);
      for (const it of items) it.variants = byItem[it.id] || [];
    }

    return res.json({
      shop_name: table.shop_name,
      shop_logo: table.logo_url || null,
      table_number: table.table_number,
      items,
    });
  } catch (err) {
    logger.error({ err }, 'Get order menu error');
    return res.status(500).json({ error: 'Failed to load menu' });
  }
});

// ---------------------------------------------------------------------------
// GET /order/:qrToken/current  — the diner's running order on this table
// Requires the order token so one diner can't read another table's bill.
// ---------------------------------------------------------------------------
router.get('/:qrToken/current', orderLimiter, async (req, res) => {
  try {
    const table = await resolveTable(req.params.qrToken);
    if (!table) return res.status(404).json({ error: 'Menu not available' });

    const payload = verifyOrderToken(readBearer(req), table.table_id);
    if (!payload) return res.json({ verified: false, items: [], total: 0 });

    const draft = await findOpenDraft(pool.request(), table.business_id, table.table_id);

    // A token is "spent" once it has produced a bill (open or already finalized).
    // If this token already created a bill on this table and that bill is no
    // longer an open draft owned by this diner, the diner must re-verify by OTP
    // to start a fresh bill (one OTP = one bill).
    const spent = await tokenAlreadyBilled(table.business_id, table.table_id, payload);
    const hasOwnDraft = draft && draft.customer_phone === payload.phone;
    if (!hasOwnDraft && spent) {
      return res.json({ verified: false, reason: 'completed', items: [], total: 0 });
    }
    if (!draft || !hasOwnDraft) {
      // Verified, but no running order of their own yet (fresh session, or the
      // table currently hosts someone else). Nothing to show; ordering rules are
      // enforced at POST time.
      return res.json({ verified: true, items: [], total: 0 });
    }

    const itemsResult = await pool.request()
      .input('bill_id', sql.UniqueIdentifier, draft.id)
      .query(`
        SELECT item_name, quantity, unit_price, line_total, kitchen_status,
               source, diner_phone
        FROM bill_items
        WHERE bill_id = @bill_id
        ORDER BY id ASC
      `);

    const items = itemsResult.recordset.map((i) => ({
      item_name: i.item_name,
      quantity: Number(i.quantity),
      line_total: Number(i.line_total),
      kitchen_status: i.kitchen_status,
      mine: i.source === 'customer' && i.diner_phone === payload.phone,
    }));
    const total = items.reduce((s, i) => s + i.line_total, 0);

    return res.json({ verified: true, bill_number: draft.bill_number, order_no: draft.order_no, items, total });
  } catch (err) {
    logger.error({ err }, 'Get current order error');
    return res.status(500).json({ error: 'Failed to load your order' });
  }
});

// ---------------------------------------------------------------------------
// POST /order/:qrToken/send-otp  — { phone }
// ---------------------------------------------------------------------------
router.post('/:qrToken/send-otp', orderLimiter, otpSendLimiter, otpPhoneDailyLimiter, async (req, res) => {
  const { phone } = req.body || {};
  if (!phone) return res.status(400).json({ error: 'phone is required' });
  try {
    const table = await resolveTable(req.params.qrToken);
    if (!table) return res.status(404).json({ error: 'Menu not available' });

    const result = await sendOtp(phone, 'order');
    return res.json({
      message: 'OTP sent.',
      ...(result.dev_otp ? { dev_otp: result.dev_otp } : {}),
    });
  } catch (err) {
    logger.error({ err }, 'Order send-otp error');
    return res.status(500).json({ error: err.message || 'Failed to send OTP' });
  }
});

// ---------------------------------------------------------------------------
// POST /order/:qrToken/verify-otp  — { phone, otp } -> order token
// ---------------------------------------------------------------------------
router.post('/:qrToken/verify-otp', orderLimiter, otpVerifyLimiter, async (req, res) => {
  const { phone, otp } = req.body || {};
  if (!phone || !otp) return res.status(400).json({ error: 'phone and otp are required' });
  try {
    const table = await resolveTable(req.params.qrToken);
    if (!table) return res.status(404).json({ error: 'Menu not available' });

    const ok = await verifyOtp(phone, otp, 'order');
    if (!ok) return res.status(401).json({ error: 'Invalid or expired OTP' });

    const token = signOrderToken({
      phone: normalisePhone(phone),
      tableId: table.table_id,
      businessId: table.business_id,
    });
    return res.json({ order_token: token });
  } catch (err) {
    logger.error({ err }, 'Order verify-otp error');
    return res.status(500).json({ error: 'Failed to verify OTP' });
  }
});

// ---------------------------------------------------------------------------
// POST /order/:qrToken  — place an order (needs a valid order token)
// body: { items: [{ item_id, variant_id?, quantity }], name? }
// ---------------------------------------------------------------------------
router.post('/:qrToken', orderLimiter, async (req, res) => {
  const { items, name } = req.body || {};
  const { lines: cleaned, error: lineError } = cleanLines(items);
  if (lineError) return res.status(400).json({ error: lineError });

  let table;
  try {
    table = await resolveTable(req.params.qrToken);
  } catch (err) {
    logger.error({ err }, 'Place order resolve error');
    return res.status(500).json({ error: 'Failed to place order' });
  }
  if (!table) return res.status(404).json({ error: 'Menu not available' });

  const payload = verifyOrderToken(readBearer(req), table.table_id);
  if (!payload) {
    return res.status(401).json({ error: 'Please verify your phone number again.' });
  }

  const transaction = new sql.Transaction(pool);
  try {
    await poolConnect;

    await transaction.begin();

    // Price every line server-side from the current menu — the browser's price
    // is never trusted. Shared with the online store so both flows price the
    // same way; see src/menuPricing.js.
    const priced = await priceLines(
      () => transaction.request(),
      table.business_id,
      cleaned,
    );

    // Find or create the table's open draft bill. A new draft is stamped to the
    // business owner's user id (bills.created_by_user_id is NOT NULL) and marks
    // the table occupied.
    let draft = await findOpenDraft(transaction.request(), table.business_id, table.table_id);

    if (draft && draft.printed_at) {
      // Pay after print: the bill was already printed and handed over — a guest
      // adding to it now would leave the paper bill short. Staff add it instead.
      throw {
        httpStatus: 409,
        code: 'table_billed',
        message: 'This table is being settled at the counter. Please wait or ask staff.',
      };
    }
    if (draft) {
      // A running order already exists on this table. Only the SAME diner (same
      // OTP-verified phone) may add more to it — a different customer must not
      // silently merge into someone else's bill.
      if (draft.customer_phone !== payload.phone) {
        throw {
          httpStatus: 409,
          code: 'table_busy',
          message: 'This table already has a running order. Please ask staff for help.',
        };
      }
    } else {
      // No open draft → this order would START a new bill.
      // 1) If the table is 'billed', the previous bill is finalized and awaiting
      //    payment at the counter — block until staff clears/settles it.
      if (table.table_status === 'billed') {
        throw {
          httpStatus: 409,
          code: 'table_billed',
          message: 'This table is being settled at the counter. Please wait or ask staff.',
        };
      }
      // 2) One OTP = one bill: if this token already produced a (now finalized)
      //    bill, it is spent — force a fresh OTP before starting another bill.
      const spent = await tokenAlreadyBilled(table.business_id, table.table_id, payload);
      if (spent) {
        throw {
          httpStatus: 401,
          code: 'reverify',
          message: 'Please verify your phone number again to place a new order.',
        };
      }
    }

    if (!draft) {
      const ownerRes = await transaction.request()
        .input('business_id', sql.UniqueIdentifier, table.business_id)
        .query(`SELECT TOP 1 id FROM users WHERE business_id = @business_id AND role = 'owner' ORDER BY created_at ASC`);
      if (ownerRes.recordset.length === 0) {
        throw { httpStatus: 500, message: 'Restaurant is not set up for ordering' };
      }
      const ownerId = ownerRes.recordset[0].id;

      // A draft: its real number is drawn when it is settled.
      const billNumber = draftBillNumber();
      const orderNo = await nextOrderNo(transaction, table.business_id);

      const createRes = await transaction.request()
        .input('business_id', sql.UniqueIdentifier, table.business_id)
        .input('bill_number', sql.NVarChar(50), billNumber)
        .input('order_no', sql.Int, orderNo)
        .input('table_id', sql.UniqueIdentifier, table.table_id)
        .input('customer_name', sql.NVarChar(200), name || null)
        .input('customer_phone', sql.NVarChar(20), payload.phone)
        .input('created_by', sql.UniqueIdentifier, ownerId)
        .input('receipt_token', sql.NVarChar(16), generateReceiptToken())
        .query(`
          INSERT INTO bills (business_id, bill_number, order_no, table_id, customer_name, customer_phone,
                             subtotal, tax_amount, total, payment_mode, status, created_by_user_id,
                             receipt_token)
          OUTPUT INSERTED.id, INSERTED.bill_number, INSERTED.order_no
          VALUES (@business_id, @bill_number, @order_no, @table_id, @customer_name, @customer_phone,
                  0, 0, 0, 'cash', 'draft', @created_by, @receipt_token)
        `);
      draft = createRes.recordset[0];

      // Mark the table occupied.
      await transaction.request()
        .input('table_id', sql.UniqueIdentifier, table.table_id)
        .input('business_id', sql.UniqueIdentifier, table.business_id)
        .query(`UPDATE tables SET status = 'occupied' WHERE id = @table_id AND business_id = @business_id AND status = 'empty'`);
    }

    // Insert the priced lines as customer-sourced, pending in the kitchen.
    for (const l of priced) {
      await transaction.request()
        .input('bill_id', sql.UniqueIdentifier, draft.id)
        .input('item_id', sql.UniqueIdentifier, l.item_id)
        .input('variant_id', sql.UniqueIdentifier, l.variant_id)
        .input('item_name', sql.NVarChar(200), l.item_name)
        .input('quantity', sql.Decimal(10, 2), l.quantity)
        .input('unit_price', sql.Decimal(12, 4), l.unit_price)
        .input('tax_rate', sql.Decimal(5, 2), l.tax_rate)
        .input('line_total', sql.Decimal(10, 2), l.line_total)
        .input('diner_phone', sql.NVarChar(20), payload.phone)
        .input('diner_name', sql.NVarChar(200), name || null)
        .query(`
          INSERT INTO bill_items (bill_id, item_id, variant_id, item_name, quantity,
                                  unit_price, tax_rate, line_total, kitchen_status,
                                  source, diner_phone, diner_name, stock_taken)
          VALUES (@bill_id, @item_id, @variant_id, @item_name, @quantity,
                  @unit_price, @tax_rate, @line_total, 'pending',
                  'customer', @diner_phone, @diner_name, 0)
        `);
    }

    // Recompute bill totals from ALL its lines (staff + customer), using the
    // same shape routes/bills.js uses when staff edit a draft: subtotal is the
    // NET sum and the tax is the gap between each line's gross line_total and
    // its net, so both paths agree on a bill they both write to. tax_amount was
    // previously pinned at 0 here, which showed the table an untaxed total for
    // the whole meal until someone finalized the bill.
    await transaction.request()
      .input('bill_id', sql.UniqueIdentifier, draft.id)
      .query(`
        UPDATE b
        SET subtotal   = agg.sub,
            tax_amount = agg.tax,
            total      = agg.sub + agg.tax + b.charges_amount
        FROM bills b
        CROSS APPLY (
          SELECT
            ISNULL(CAST(SUM(bi.quantity * bi.unit_price) AS DECIMAL(18,4)), 0) AS sub,
            ISNULL(ROUND(SUM(bi.line_total - bi.quantity * bi.unit_price), 2), 0) AS tax
          FROM bill_items bi WHERE bi.bill_id = @bill_id
        ) agg
        WHERE b.id = @bill_id
      `);

    // The diner's dishes go straight to the kitchen — there is no Hold step
    // on a QR order. Additions only: a diner never takes back what staff sent.
    const kots = await issueKot(transaction, table.business_id, draft.id, { addOnly: true });

    await transaction.commit();
    if (kots.length) broadcast(table.business_id, { type: 'kot' });

    // Not awaited, never throws — see customers.js.
    upsertCustomer(table.business_id, payload.phone, name);

    // Live refresh: kitchen (new dishes), tables (now occupied), drafts list.
    // A WebSocket only reaches a device whose app is OPEN — the OS suspends the
    // socket the moment it is backgrounded — so this alone left an order placed
    // at a table invisible until someone picked the phone up. The pushes below
    // are what actually wake a device, exactly as the online store does it.
    broadcast(table.business_id, { type: 'kitchen' });
    broadcast(table.business_id, { type: 'tables' });
    broadcast(table.business_id, { type: 'drafts' });

    // Fire-and-forget: a notification that fails must never fail the order the
    // customer has already been told was placed.
    const tableLabel = `Table ${table.table_number}`;
    sendTableOrderNotification(pool, sql, table.business_id, {
      tableLabel,
      dinerName: name || null,
      total: round2(priced.reduce((s, l) => s + l.line_total, 0)),
      itemCount: priced.reduce((s, l) => s + l.quantity, 0),
    }).catch((e) => logger.error({ err: e }, 'table order notification failed'));

    // Silent data ping for the kitchen's own devices, so its queue refreshes
    // even when its screen has been backgrounded. Written long ago and never
    // wired up to anything until now.
    sendKitchenNotification(pool, sql, table.business_id, {
      isNew: true,
      tableLabel,
    }).catch((e) => logger.error({ err: e }, 'kitchen notification failed'));

    return res.status(201).json({ success: true, bill_number: draft.bill_number, order_no: draft.order_no });
  } catch (err) {
    try { await transaction.rollback(); } catch (_) {}
    if (err && err.httpStatus) {
      return res.status(err.httpStatus).json({
        error: err.message,
        ...(err.code ? { code: err.code } : {}),
      });
    }
    logger.error({ err }, 'Place customer order error');
    return res.status(500).json({ error: 'Failed to place order' });
  }
});

module.exports = router;
