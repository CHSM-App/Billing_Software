'use strict';

// =============================================================================
// Internal admin dashboard — mounted at /admin (see server.js).
//
//   GET  /admin/:slug                 -> dashboard HTML (gated by ADMIN_URL_SLUG)
//   POST /admin/api/login             -> { username, password } -> admin JWT
//   GET  /admin/api/businesses        -> cross-business list (admin JWT)
//   PUT  /admin/api/businesses/:id    -> update subscription + flags (admin JWT)
//
// This is a platform-operator tool, entirely separate from the business-user
// JWT world. Two layers of protection:
//   1. The dashboard HTML is only reachable at the unguessable /admin/<slug>.
//   2. Every /admin/api/* call requires an admin session token (issued by
//      /admin/api/login after a username/password check), signed with
//      ADMIN_JWT_SECRET. The slug is NOT required on API calls (the token is).
//
// All credentials live in backend/.env:
//   ADMIN_URL_SLUG, ADMIN_USERNAME, ADMIN_PASSWORD, ADMIN_JWT_SECRET
// =============================================================================

const express = require('express');
const jwt = require('jsonwebtoken');
const crypto = require('crypto');
const path = require('path');
const fs = require('fs');
const { pool, poolConnect, sql } = require('../db');
const logger = require('../logger');
const { logAdjustment } = require('../stockLedger');
const { validateNumber, validateText } = require('../validate');
const { forgetCustomersAccess } = require('../customers');
const authState = require('../authState');
const { MAX_UNIT_LEN } = require('./items');
const { register } = require('./auth');
const { adminLoginLimiter } = require('../middleware/rateLimiter');
const { MONTH_START_UTC_SQL, scanConfig } = require('../purchaseScan');

const router = express.Router();

// The dashboard HTML shell, shipped with the code (survives CI deploys, which
// rebuild backend/public but never touch src/static).
const DASHBOARD_PATH = path.join(__dirname, '..', 'static', 'admin', 'index.html');
try {
  const st = fs.statSync(DASHBOARD_PATH);
  logger.info({ path: DASHBOARD_PATH, bytes: st.size }, 'admin dashboard shell found');
} catch (e) {
  logger.error({ path: DASHBOARD_PATH, err: e.message }, 'admin dashboard shell MISSING at boot');
}

const ADMIN_JWT_SECRET = process.env.ADMIN_JWT_SECRET;
const ADMIN_SESSION_TTL = '12h';

// Managed (non-owner) staff roles — must match routes/staff.js MANAGED_ROLES.
const MANAGED_ROLES_SQL = "'cashier', 'server', 'kitchen'";
const VALID_STATUSES = ['pending', 'active', 'suspended', 'expired'];
const VALID_WHATSAPP_MODES = ['deeplink', 'api'];

// ---------------------------------------------------------------------------
// Constant-time string comparison (avoids leaking length/timing on the secret).
// ---------------------------------------------------------------------------
function safeEqual(a, b) {
  const ba = Buffer.from(String(a));
  const bb = Buffer.from(String(b));
  if (ba.length !== bb.length) {
    // Still do a compare against self to keep timing uniform, then fail.
    crypto.timingSafeEqual(ba, ba);
    return false;
  }
  return crypto.timingSafeEqual(ba, bb);
}

// ---------------------------------------------------------------------------
// Admin session middleware — verifies the Bearer admin JWT.
// ---------------------------------------------------------------------------
function requireAdmin(req, res, next) {
  const header = req.headers['authorization'] || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : null;
  if (!token) return res.status(401).json({ error: 'Not authenticated' });
  try {
    const payload = jwt.verify(token, ADMIN_JWT_SECRET);
    if (payload.typ !== 'admin') throw new Error('wrong token type');
    req.admin = payload;
    return next();
  } catch {
    return res.status(401).json({ error: 'Invalid or expired admin session' });
  }
}

// ---------------------------------------------------------------------------
// GET /admin/static/xlsx.full.min.js — SheetJS for the item import, served
// from our own code instead of cdn.sheetjs.com. The dashboard holds a
// platform-admin token, so a script from a third-party host was a way to take
// it over. Two path segments, so the /:slug route below never sees it.
// ---------------------------------------------------------------------------
const XLSX_PATH = path.join(__dirname, '..', 'static', 'admin', 'xlsx.full.min.js');
router.get('/static/xlsx.full.min.js', (req, res) => {
  fs.readFile(XLSX_PATH, (err, buf) => {
    if (err) {
      logger.error({ err, path: XLSX_PATH }, 'xlsx.full.min.js read failed');
      return res.status(500).end();
    }
    res.set('Content-Type', 'application/javascript; charset=utf-8');
    res.set('Cache-Control', 'public, max-age=86400');
    return res.send(buf);
  });
});

// ---------------------------------------------------------------------------
// GET /admin/:slug — serve the dashboard HTML if the slug matches.
// A wrong/missing slug returns 404 (indistinguishable from any other bad path)
// so the dashboard's existence isn't advertised.
// ---------------------------------------------------------------------------
router.get('/:slug', (req, res) => {
  if (!process.env.ADMIN_URL_SLUG || req.params.slug !== process.env.ADMIN_URL_SLUG) {
    return res.status(404).send('<h2>Not found</h2>');
  }
  // Read + send the bytes ourselves instead of res.sendFile: under iisnode,
  // sendFile's internal `send` can 404 on a file that exists (path/stat quirks
  // via the named-pipe FS) and swallow the real error — the request then falls
  // through to the SPA catch-all, so the browser loads the app shell and its
  // router prints "No routes matched /admin/…". fs.readFile is reliable and
  // surfaces the true errno. (Same fix the /order page uses.)
  return fs.readFile(DASHBOARD_PATH, (err, buf) => {
    if (err) {
      logger.error({ err, path: DASHBOARD_PATH }, 'Admin dashboard file read failed');
      return res.status(500).send('Admin dashboard is temporarily unavailable.');
    }
    res.set('Content-Type', 'text/html; charset=utf-8');
    res.set('Cache-Control', 'no-store, no-cache, must-revalidate');
    return res.send(buf);
  });
});

// ---------------------------------------------------------------------------
// POST /admin/api/login — { username, password } -> { token }
// ---------------------------------------------------------------------------
router.post('/api/login', adminLoginLimiter, express.json(), (req, res) => {
  const { username, password } = req.body || {};
  if (!username || !password) {
    return res.status(400).json({ error: 'username and password are required' });
  }
  const okUser = safeEqual(username, process.env.ADMIN_USERNAME || '');
  const okPass = safeEqual(password, process.env.ADMIN_PASSWORD || '');
  // Evaluate both regardless of the first result to keep timing uniform.
  if (!okUser || !okPass) {
    return res.status(401).json({ error: 'Invalid credentials' });
  }
  const token = jwt.sign({ typ: 'admin', sub: username }, ADMIN_JWT_SECRET, {
    expiresIn: ADMIN_SESSION_TTL,
  });
  return res.json({ token });
});

// ---------------------------------------------------------------------------
// GET /admin/api/businesses — full cross-business list for the dashboard.
// Joins businesses + owner user + subscription + live staff count.
// ---------------------------------------------------------------------------
router.get('/api/businesses', requireAdmin, async (req, res) => {
  try {
    await poolConnect;
    const result = await pool.request().query(`
      SELECT
        b.id, b.name, b.business_type, b.phone, b.address,
        b.is_verified, b.whatsapp_mode, b.created_at, b.last_active_at,
        u.name  AS owner_name,
        u.phone AS owner_phone,
        s.status            AS sub_status,
        s.expires_at        AS sub_expires_at,
        s.max_offline_days  AS max_offline_days,
        s.grace_period_days AS grace_period_days,
        s.is_trial          AS is_trial,
        s.max_staff         AS max_staff,
        s.allow_mobile      AS allow_mobile,
        s.allow_desktop     AS allow_desktop,
        s.allow_online_store AS allow_online_store,
        s.allow_customers   AS allow_customers,
        s.allow_purchase_scan AS allow_purchase_scan,
        s.purchase_scan_limit AS purchase_scan_limit,
        -- AI bill scans this (IST) month. Only 'ok' ones use the allowance.
        (SELECT COUNT(*) FROM purchase_scans ps
           WHERE ps.business_id = b.id AND ps.status = 'ok'
             AND ps.created_at >= ${MONTH_START_UTC_SQL}) AS scans_month,
        (SELECT COUNT(*) FROM purchase_scans ps
           WHERE ps.business_id = b.id AND ps.status = 'failed'
             AND ps.created_at >= ${MONTH_START_UTC_SQL}) AS scans_failed_month,
        -- WhatsApp receipts this (IST) month (migration 077). 'opened' is a
        -- deeplink tap on the cashier's own WhatsApp — free, and unconfirmed.
        (SELECT COUNT(*) FROM whatsapp_bill_log w
           WHERE w.business_id = b.id AND w.status = 'sent'
             AND w.created_at >= ${MONTH_START_UTC_SQL}) AS wa_sent_month,
        (SELECT COUNT(*) FROM whatsapp_bill_log w
           WHERE w.business_id = b.id AND w.status = 'failed'
             AND w.created_at >= ${MONTH_START_UTC_SQL}) AS wa_failed_month,
        (SELECT COUNT(*) FROM whatsapp_bill_log w
           WHERE w.business_id = b.id AND w.status = 'opened'
             AND w.created_at >= ${MONTH_START_UTC_SQL}) AS wa_deeplink_month,
        (SELECT COUNT(*) FROM users su
           WHERE su.business_id = b.id
             AND su.role IN (${MANAGED_ROLES_SQL})) AS staff_count,
        (SELECT COUNT(*) FROM bills bl
           WHERE bl.business_id = b.id
             AND bl.status = 'finalized') AS bill_count,
        (SELECT COUNT(*) FROM items it
           WHERE it.business_id = b.id AND it.is_active = 1) AS item_count,
        adr.created_at    AS deletion_requested_at,
        adr.scheduled_for AS deletion_scheduled_for,
        adr.reason        AS deletion_reason
      FROM businesses b
      LEFT JOIN users u ON u.business_id = b.id AND u.role = 'owner'
      LEFT JOIN subscriptions s ON s.business_id = b.id
      -- The owner filled the account-deletion form (landing page). At most one
      -- pending row per business (UX_adr_business_pending), so no fan-out.
      LEFT JOIN account_deletion_requests adr
        ON adr.business_id = b.id AND adr.status = 'pending'
      ORDER BY b.created_at DESC
    `);

    // Everyone at each business with the app build they last reported, for the
    // Manage drawer. One query for all businesses, grouped here.
    const userRows = await pool.request().query(`
      SELECT business_id, name, phone, role, is_active, app_version
      FROM users
      ORDER BY CASE WHEN role = 'owner' THEN 0 ELSE 1 END, name
    `);
    const usersByBiz = {};
    for (const u of userRows.recordset) {
      (usersByBiz[u.business_id] ||= []).push({
        name:        u.name,
        phone:       u.phone,
        role:        u.role,
        is_active:   u.is_active == null ? true : !!u.is_active,
        app_version: u.app_version ?? null,
      });
    }

    const defaultScanLimit = scanConfig().monthlyLimit;
    const businesses = result.recordset.map((r) => ({
      id:                r.id,
      name:              r.name,
      business_type:     r.business_type,
      phone:             r.phone,
      address:           r.address ?? null,
      is_verified:       !!r.is_verified,
      whatsapp_mode:     r.whatsapp_mode || 'deeplink',
      created_at:        r.created_at,
      last_active_at:    r.last_active_at ?? null,
      owner_name:        r.owner_name ?? null,
      owner_phone:       r.owner_phone ?? null,
      subscription: r.sub_status == null ? null : {
        status:            r.sub_status,
        expires_at:        r.sub_expires_at,
        max_offline_days:  r.max_offline_days,
        grace_period_days: r.grace_period_days,
        is_trial:          !!r.is_trial,
        max_staff:         r.max_staff,
        allow_mobile:      !!r.allow_mobile,
        allow_desktop:     !!r.allow_desktop,
        allow_online_store: r.allow_online_store == null ? true : !!r.allow_online_store,
        allow_customers:   r.allow_customers == null ? true : !!r.allow_customers,
        // NULL = never switched on: scanning is opt-in because it costs money.
        allow_purchase_scan: !!r.allow_purchase_scan,
        purchase_scan_limit: r.purchase_scan_limit ?? defaultScanLimit,
        purchase_scan_limit_is_default: r.purchase_scan_limit == null,
      },
      scans_month:        r.scans_month ?? 0,
      scans_failed_month: r.scans_failed_month ?? 0,
      wa_sent_month:      r.wa_sent_month ?? 0,
      wa_failed_month:    r.wa_failed_month ?? 0,
      wa_deeplink_month:  r.wa_deeplink_month ?? 0,
      // Shown as the placeholder when a business has no limit of its own.
      default_scan_limit: defaultScanLimit,
      staff_count:       r.staff_count,
      bill_count:        r.bill_count,
      item_count:        r.item_count,
      users:             usersByBiz[r.id] || [],
      deletion_request: r.deletion_requested_at == null ? null : {
        requested_at:  r.deletion_requested_at,
        scheduled_for: r.deletion_scheduled_for,
        reason:        r.deletion_reason ?? null,
      },
    }));

    return res.json({ businesses });
  } catch (err) {
    logger.error({ err }, 'admin list businesses error');
    return res.status(500).json({ error: 'Failed to load businesses' });
  }
});

// ---------------------------------------------------------------------------
// PUT /admin/api/businesses/:id — update a business's subscription + flags.
// Body may include any of:
//   status, expires_at, max_offline_days, grace_period_days,
//   max_staff, allow_mobile, allow_desktop, allow_online_store, allow_customers,
//   allow_purchase_scan, purchase_scan_limit (null = .env default)
//                                              (-> subscriptions, upserted)
//   whatsapp_mode, is_verified                  (-> businesses)
// Only the provided fields are changed. Upserts with a
// MERGE so a business with no subscription row still gets one created.
// ---------------------------------------------------------------------------
router.put('/api/businesses/:id', requireAdmin, express.json(), async (req, res) => {
  const businessId = req.params.id;
  const {
    status, expires_at, max_offline_days, grace_period_days,
    max_staff, allow_mobile, allow_desktop, allow_online_store, allow_customers, is_trial,
    allow_purchase_scan, purchase_scan_limit,
    whatsapp_mode, is_verified,
  } = req.body || {};

  // ── Validation ────────────────────────────────────────────────────────────
  if (status !== undefined && !VALID_STATUSES.includes(status)) {
    return res.status(400).json({ error: `status must be one of: ${VALID_STATUSES.join(', ')}` });
  }
  if (whatsapp_mode !== undefined && !VALID_WHATSAPP_MODES.includes(whatsapp_mode)) {
    return res.status(400).json({ error: `whatsapp_mode must be one of: ${VALID_WHATSAPP_MODES.join(', ')}` });
  }
  let expiresDate;
  if (expires_at !== undefined) {
    expiresDate = new Date(expires_at);
    if (isNaN(expiresDate.getTime())) {
      return res.status(400).json({ error: 'expires_at is not a valid date' });
    }
  }
  const intFields = { max_offline_days, grace_period_days, max_staff };
  for (const [k, v] of Object.entries(intFields)) {
    if (v !== undefined && (!Number.isInteger(v) || v < 0)) {
      return res.status(400).json({ error: `${k} must be a non-negative integer` });
    }
  }
  // null is meaningful here: back to the .env default allowance.
  if (purchase_scan_limit !== undefined && purchase_scan_limit !== null
      && (!Number.isInteger(purchase_scan_limit) || purchase_scan_limit < 0)) {
    return res.status(400).json({ error: 'purchase_scan_limit must be a non-negative integer or null' });
  }

  try {
    await poolConnect;

    // Confirm the business exists (so we don't silently upsert a subscription
    // for a non-existent business_id, which would also FK-fail).
    const bizCheck = await pool.request()
      .input('id', sql.UniqueIdentifier, businessId)
      .query(`SELECT id FROM businesses WHERE id = @id`);
    if (bizCheck.recordset.length === 0) {
      return res.status(404).json({ error: 'Business not found' });
    }

    // ── businesses fields (whatsapp_mode, is_verified) ──────────────────────
    const bizSets = [];
    const bizReq = pool.request().input('id', sql.UniqueIdentifier, businessId);
    if (whatsapp_mode !== undefined) {
      bizReq.input('whatsapp_mode', sql.NVarChar(20), whatsapp_mode);
      bizSets.push('whatsapp_mode = @whatsapp_mode');
    }
    if (is_verified !== undefined) {
      bizReq.input('is_verified', sql.Bit, is_verified ? 1 : 0);
      bizSets.push('is_verified = @is_verified');
    }
    if (bizSets.length > 0) {
      await bizReq.query(`UPDATE businesses SET ${bizSets.join(', ')} WHERE id = @id`);
    }

    // ── subscription fields (upsert via MERGE) ──────────────────────────────
    const subProvided = [status, expires_at, max_offline_days, grace_period_days,
      max_staff, allow_mobile, allow_desktop, allow_online_store, allow_customers, is_trial,
      allow_purchase_scan, purchase_scan_limit]
      .some((v) => v !== undefined);

    if (subProvided) {
      // Read current row so an upsert of a partial set keeps existing values
      // for the fields the admin didn't send.
      const cur = await pool.request()
        .input('id', sql.UniqueIdentifier, businessId)
        .query(`SELECT status, expires_at, max_offline_days, grace_period_days,
                       max_staff, allow_mobile, allow_desktop, allow_online_store, allow_customers, is_trial,
                       allow_purchase_scan, purchase_scan_limit
                FROM subscriptions WHERE business_id = @id`);
      const c = cur.recordset[0] || {};

      // Resolve effective values (provided → keep current → sensible default).
      const effStatus          = status           !== undefined ? status           : (c.status ?? 'active');
      const effExpires         = expires_at       !== undefined ? expiresDate      : (c.expires_at ?? new Date(Date.now() + 365 * 24 * 60 * 60 * 1000));
      const effMaxOffline      = max_offline_days  !== undefined ? max_offline_days : (c.max_offline_days ?? 30);
      const effGrace           = grace_period_days !== undefined ? grace_period_days: (c.grace_period_days ?? 5);
      const effMaxStaff        = max_staff         !== undefined ? max_staff        : (c.max_staff ?? 10);
      const effAllowMobile     = allow_mobile      !== undefined ? (allow_mobile ? 1 : 0)  : (c.allow_mobile  != null ? c.allow_mobile  : 1);
      const effAllowDesktop    = allow_desktop     !== undefined ? (allow_desktop ? 1 : 0) : (c.allow_desktop != null ? c.allow_desktop : 1);
      const effAllowOnlineStore = allow_online_store !== undefined ? (allow_online_store ? 1 : 0) : (c.allow_online_store != null ? c.allow_online_store : 1);
      const effAllowCustomers  = allow_customers   !== undefined ? (allow_customers ? 1 : 0)  : (c.allow_customers != null ? c.allow_customers : 1);
      const effIsTrial         = is_trial          !== undefined ? (is_trial ? 1 : 0)      : (c.is_trial      != null ? c.is_trial      : 0);
      // Scanning defaults OFF (NULL = blocked); the limit stays NULL = .env default.
      const effAllowScan       = allow_purchase_scan !== undefined ? (allow_purchase_scan ? 1 : 0) : (c.allow_purchase_scan ?? null);
      const effScanLimit       = purchase_scan_limit !== undefined ? purchase_scan_limit : (c.purchase_scan_limit ?? null);

      const mReq = pool.request()
        .input('business_id', sql.UniqueIdentifier, businessId)
        .input('status', sql.NVarChar(20), effStatus)
        .input('expires_at', sql.DateTime2, effExpires)
        .input('max_offline_days', sql.Int, effMaxOffline)
        .input('grace_period_days', sql.Int, effGrace)
        .input('max_staff', sql.Int, effMaxStaff)
        .input('allow_mobile', sql.Bit, effAllowMobile)
        .input('allow_desktop', sql.Bit, effAllowDesktop)
        .input('allow_online_store', sql.Bit, effAllowOnlineStore)
        .input('allow_customers', sql.Bit, effAllowCustomers)
        .input('is_trial', sql.Bit, effIsTrial)
        .input('allow_purchase_scan', sql.Bit, effAllowScan)
        .input('purchase_scan_limit', sql.Int, effScanLimit);

      await mReq.query(`
        MERGE subscriptions AS target
        USING (SELECT @business_id AS business_id) AS source
          ON target.business_id = source.business_id
        WHEN MATCHED THEN
          UPDATE SET
            status            = @status,
            expires_at        = @expires_at,
            max_offline_days  = @max_offline_days,
            grace_period_days = @grace_period_days,
            max_staff         = @max_staff,
            allow_mobile      = @allow_mobile,
            allow_desktop     = @allow_desktop,
            allow_online_store = @allow_online_store,
            allow_customers   = @allow_customers,
            is_trial          = @is_trial,
            allow_purchase_scan = @allow_purchase_scan,
            purchase_scan_limit = @purchase_scan_limit,
            updated_at        = GETUTCDATE()
        WHEN NOT MATCHED THEN
          INSERT (business_id, status, expires_at, max_offline_days, grace_period_days,
                  max_staff, allow_mobile, allow_desktop, allow_online_store, allow_customers, is_trial,
                  allow_purchase_scan, purchase_scan_limit)
          VALUES (@business_id, @status, @expires_at, @max_offline_days, @grace_period_days,
                  @max_staff, @allow_mobile, @allow_desktop, @allow_online_store, @allow_customers, @is_trial,
                  @allow_purchase_scan, @purchase_scan_limit);
      `);

      // The Customers routes cache this switch for a minute; make the admin's
      // change bite immediately.
      if (allow_customers !== undefined) forgetCustomersAccess(businessId);
      // Subscription changes (suspend, renew, expiry) reach requireAuth at once.
      authState.forgetBusiness(businessId);

      // Activating a paid subscription should also verify the business, matching
      // the old activate endpoint's behaviour — unless the admin explicitly
      // sent is_verified in this same request.
      if (status === 'active' && is_verified === undefined) {
        await pool.request()
          .input('id', sql.UniqueIdentifier, businessId)
          .query(`UPDATE businesses SET is_verified = 1 WHERE id = @id`);
      }
    }

    return res.json({ ok: true });
  } catch (err) {
    logger.error({ err }, 'admin update business error');
    return res.status(500).json({ error: 'Failed to update business' });
  }
});

// ---------------------------------------------------------------------------
// Item Excel import. The dashboard reads the sheet in the browser (SheetJS) and
// posts one object per spreadsheet row:
//   { row, major_category, category, name, unit, price, tax_rate,
//     price_inclusive_tax, hsn_code, barcode, stock_quantity, low_stock_threshold,
//     variant_label, variant_price, variant_barcode, variant_stock,
//     variant_low_stock_threshold }
// Rows sharing an Item Name with a Variant Name form ONE item with sizes; the
// item-level fields are read from its first row. Mirrors the rules of
// POST /api/items + POST /api/items/:id/variants.
// ---------------------------------------------------------------------------
const YES = ['yes', 'y', 'true', '1'];

function blank(v) { return v === undefined || v === null || String(v).trim() === ''; }
function txt(v) { return blank(v) ? null : String(v).trim(); }
function num(v) { return blank(v) ? null : parseFloat(v); }

/// Groups + validates raw rows. Pure (no DB) so it can be unit-tested.
/// Returns { items, errors } — errors are "Row N: …" strings.
function parseImportRows(rows) {
  const errors = [];
  const groups = new Map(); // lower(name) -> [row, ...]
  if (!Array.isArray(rows) || rows.length === 0) {
    return { items: [], errors: ['The sheet has no item rows'] };
  }
  for (const r of rows) {
    const name = txt(r.name);
    if (!name) { errors.push(`Row ${r.row}: Item Name is required`); continue; }
    const key = name.toLowerCase();
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(r);
  }

  const items = [];
  for (const group of groups.values()) {
    const f = group[0];
    const at = `Row ${f.row}`;
    const unit = txt(f.unit) ? txt(f.unit).toLowerCase() : 'piece';
    const sized = group.some((r) => !blank(r.variant_label));
    const bad = validateText(f.name, 'Item Name', 200)
      || validateText(f.major_category, 'Major Category', 100)
      || validateText(f.category, 'Category', 100)
      || validateText(f.hsn_code, 'HSN Code', 10)
      || validateText(unit, 'Unit', MAX_UNIT_LEN)
      || validateNumber(f.tax_rate, 'Tax Rate', { max: 100 })
      || (sized ? null : validateNumber(f.price, 'Price')
        || validateText(f.barcode, 'Barcode', 100)
        || validateNumber(f.stock_quantity, 'Stock Quantity')
        || validateNumber(f.low_stock_threshold, 'Low Stock Alert'));
    if (bad) { errors.push(`${at}: ${bad}`); continue; }

    const item = {
      row: f.row,
      name: txt(f.name),
      major_category: txt(f.major_category),
      category: txt(f.category),
      unit,
      tax_rate: num(f.tax_rate),
      price_inclusive_tax: YES.includes(String(f.price_inclusive_tax ?? '').trim().toLowerCase()),
      hsn_code: txt(f.hsn_code),
      // A sized item owns no price/barcode/stock — its variants carry them.
      price: sized ? null : num(f.price),
      barcode: sized ? null : txt(f.barcode),
      stock_quantity: sized ? null : num(f.stock_quantity),
      low_stock_threshold: sized ? null : (num(f.low_stock_threshold) ?? 50),
      variants: [],
    };

    if (!sized) {
      if (group.length > 1) {
        errors.push(`Row ${group[1].row}: "${item.name}" appears more than once (fill Variant Name for sizes)`);
      } else if (item.price == null) {
        errors.push(`${at}: Price is required for "${item.name}" (or add variants)`);
      } else {
        items.push(item);
      }
      continue;
    }

    const labels = new Set();
    const vBarcodes = new Set();
    let ok = true;
    group.forEach((r, i) => {
      const label = txt(r.variant_label);
      const vBad = (label ? null : `"${item.name}" has variants — Variant Name is required on every row`)
        || validateText(label, 'Variant Name', 50)
        || validateNumber(r.variant_price, 'Variant Price')
        || (blank(r.variant_price) ? 'Variant Price is required' : null)
        || validateText(r.variant_barcode, 'Variant Barcode', 100)
        || validateNumber(r.variant_stock, 'Variant Stock')
        || validateNumber(r.variant_low_stock_threshold, 'Variant Low Stock Alert')
        || (labels.has(label.toLowerCase()) ? `Variant "${label}" is repeated for "${item.name}"` : null)
        || (txt(r.variant_barcode) && vBarcodes.has(txt(r.variant_barcode))
          ? `Variant Barcode ${txt(r.variant_barcode)} is repeated for "${item.name}"` : null);
      if (vBad) { errors.push(`Row ${r.row}: ${vBad}`); ok = false; return; }
      labels.add(label.toLowerCase());
      if (txt(r.variant_barcode)) vBarcodes.add(txt(r.variant_barcode));
      item.variants.push({
        label,
        price: num(r.variant_price),
        barcode: txt(r.variant_barcode),
        stock_quantity: num(r.variant_stock),
        low_stock_threshold: num(r.variant_low_stock_threshold),
        sort_order: i,
      });
    });
    if (ok) items.push(item);
  }

  // Item barcodes are unique per business (UQ_items_business_barcode).
  const seen = new Map();
  for (const it of items) {
    if (!it.barcode) continue;
    if (seen.has(it.barcode)) errors.push(`Row ${it.row}: Barcode ${it.barcode} is already used on row ${seen.get(it.barcode)}`);
    else seen.set(it.barcode, it.row);
  }
  return { items, errors };
}

// POST /admin/api/accounts — create a business + owner without OTP.
// Same body and rules as POST /api/register (routes/auth.js).
router.post('/api/accounts', requireAdmin, (req, res, next) => {
  logger.info({ admin: req.admin.sub, owner_phone: req.body?.owner_phone }, 'admin account create');
  next();
}, register);

// POST /admin/api/businesses/:id/items/import — { rows: [...] }
// All-or-nothing: any error → 400 with the full error list, nothing inserted.
// Body limit (5mb) is set in server.js — the global JSON parser runs first.
router.post('/api/businesses/:id/items/import', requireAdmin, async (req, res) => {
  const businessId = req.params.id;
  const { items, errors } = parseImportRows((req.body || {}).rows);
  if (errors.length) return res.status(400).json({ error: 'Fix the rows below and upload again', errors });

  try {
    await poolConnect;
    const bizCheck = await pool.request()
      .input('id', sql.UniqueIdentifier, businessId)
      .query(`SELECT id FROM businesses WHERE id = @id`);
    if (bizCheck.recordset.length === 0) {
      return res.status(404).json({ error: 'Business not found' });
    }

    // Same duplicate rules as the app: active item names, business-wide barcodes.
    const existing = await pool.request()
      .input('id', sql.UniqueIdentifier, businessId)
      .query(`SELECT LOWER(LTRIM(RTRIM(name))) AS name, barcode, is_active
              FROM items WHERE business_id = @id`);
    const names = new Set(existing.recordset.filter((r) => r.is_active).map((r) => r.name));
    const barcodes = new Set(existing.recordset.filter((r) => r.barcode).map((r) => r.barcode));
    const dbErrors = [];
    for (const it of items) {
      if (names.has(it.name.toLowerCase())) dbErrors.push(`Row ${it.row}: An item named "${it.name}" already exists`);
      if (it.barcode && barcodes.has(it.barcode)) dbErrors.push(`Row ${it.row}: Barcode ${it.barcode} is already used by another item`);
    }
    if (dbErrors.length) return res.status(400).json({ error: 'Fix the rows below and upload again', errors: dbErrors });

    const tx = pool.transaction();
    await tx.begin();
    let variantCount = 0;
    try {
      for (const it of items) {
        const ins = await tx.request()
          .input('business_id', sql.UniqueIdentifier, businessId)
          .input('name', sql.NVarChar(200), it.name)
          .input('barcode', sql.NVarChar(100), it.barcode)
          .input('major_category', sql.NVarChar(100), it.major_category)
          .input('category', sql.NVarChar(100), it.category)
          .input('price', sql.Decimal(10, 2), it.price)
          .input('tax_rate', sql.Decimal(5, 2), it.tax_rate)
          .input('price_inclusive_tax', sql.Bit, it.price_inclusive_tax ? 1 : 0)
          .input('hsn_code', sql.NVarChar(10), it.hsn_code)
          .input('stock_quantity', sql.Decimal(10, 2), it.stock_quantity)
          .input('unit', sql.NVarChar(20), it.unit)
          .input('low_stock_threshold', sql.Decimal(10, 2), it.low_stock_threshold)
          .query(`
            INSERT INTO items (business_id, name, barcode, major_category, category, price, tax_rate, price_inclusive_tax, hsn_code, stock_quantity, unit, low_stock_threshold)
            OUTPUT INSERTED.id
            VALUES (@business_id, @name, @barcode, @major_category, @category, @price, @tax_rate, @price_inclusive_tax, @hsn_code, @stock_quantity, @unit, @low_stock_threshold)
          `);
        const itemId = ins.recordset[0].id;
        await logAdjustment(tx, businessId, { itemId }, null, it.stock_quantity);
        for (const v of it.variants) {
          const vIns = await tx.request()
            .input('item_id', sql.UniqueIdentifier, itemId)
            .input('label', sql.NVarChar(50), v.label)
            .input('price', sql.Decimal(10, 2), v.price)
            .input('barcode', sql.NVarChar(100), v.barcode)
            .input('stock_quantity', sql.Decimal(10, 2), v.stock_quantity)
            .input('low_stock_threshold', sql.Decimal(10, 2), v.low_stock_threshold)
            .input('sort_order', sql.Int, v.sort_order)
            .query(`
              INSERT INTO item_variants (item_id, label, price, barcode, stock_quantity, low_stock_threshold, sort_order)
              OUTPUT INSERTED.id
              VALUES (@item_id, @label, @price, @barcode, @stock_quantity, @low_stock_threshold, @sort_order)
            `);
          await logAdjustment(tx, businessId, { variantId: vIns.recordset[0].id }, null, v.stock_quantity);
          variantCount++;
        }
      }
      await tx.commit();
    } catch (err) {
      await tx.rollback();
      throw err;
    }

    logger.info({ businessId, items: items.length, variants: variantCount, admin: req.admin.sub }, 'admin item import');
    return res.json({ ok: true, items: items.length, variants: variantCount });
  } catch (err) {
    logger.error({ err }, 'admin item import error');
    return res.status(500).json({ error: 'Failed to import items' });
  }
});

module.exports = router;
module.exports.parseImportRows = parseImportRows;
