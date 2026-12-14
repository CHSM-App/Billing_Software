const express = require('express');
const path = require('path');
const fs = require('fs');
const { pool, poolConnect, sql } = require('../db');
const { requireAuth } = require('../auth');
const audit = require('../audit');
const { broadcast } = require('../realtime');
const logger = require('../logger');
const billSettings = require('../billSettings');
const businessPrefs = require('../businessPrefs');
const batches = require('../batches');
const { isBusinessPhone } = require('../validate');
const {
  uniqueStoreToken, validateSlug, isSlugAvailable, looksAutoDerived,
} = require('../storeToken');

const router = express.Router();

/** The columns _formatBusiness() expects. Shared by the two places that read a
 *  profile row back after a write, so they can never drift apart. */
const PROFILE_COLUMNS = `
  id, name, business_type, address, phone,
  inventory_enabled, warranty_enabled, has_barcode_scanner,
  self_order_enabled,
  gst_number, pan_number, fssai_number, email, website,
  city, state, pincode, logo_url, print_logo,
  bill_prefix, bill_footer_note, bill_settings,
  gst_enabled, default_sac_code, round_off_enabled, show_item_no, quotations_enabled,
  staff_can_edit_price,
  batch_tracking_enabled, staff_see_cost,
  store_enabled, store_token, store_delivery_enabled,
  store_delivery_charge, store_payment_qr_url, store_upi_id,
  store_advance_percent, store_payment_required,
  created_at
`;

// Only the owner of the business may read or modify the profile.
function ownerOnly(req, res, next) {
  if (req.user.role !== 'owner') {
    return res.status(403).json({ error: 'Owner access required' });
  }
  return next();
}

// Validate GSTIN format: 2-digit state + 10-char PAN + 1 entity + 1 checksum + Z
// Example: 27ABCDE1234F1Z5
const GSTIN_RE = /^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$/;
// PAN: 5 letters + 4 digits + 1 letter
const PAN_RE = /^[A-Z]{5}[0-9]{4}[A-Z]{1}$/;
// Pincode: 6 digits
const PIN_RE = /^[0-9]{6}$/;
// FSSAI license number: exactly 14 digits
const FSSAI_RE = /^[0-9]{14}$/;
// UPI VPA: handle@psp, e.g. 9422229951@ybl or shop.name@okhdfcbank. Deliberately
// loose on the handle (banks allow dots, dashes, underscores) and strict that a
// PSP suffix exists — a VPA with no @ would build a payment link to nowhere.
const UPI_RE = /^[a-zA-Z0-9._-]{2,64}@[a-zA-Z][a-zA-Z0-9.]{1,30}$/;

// ---------------------------------------------------------------------------
// GET /api/businesses/profile
// Returns the full business profile for the authenticated user's business.
// ---------------------------------------------------------------------------
router.get('/profile', requireAuth, ownerOnly, async (req, res) => {
  try {
    await poolConnect;
    const result = await pool.request()
      .input('id', sql.UniqueIdentifier, req.user.business_id)
      .input('user_id', sql.UniqueIdentifier, req.user.user_id)
      .query(`
        SELECT
          b.id, b.name, b.business_type, b.address, b.phone,
          b.inventory_enabled, b.warranty_enabled, b.has_barcode_scanner,
          b.self_order_enabled,
          b.gst_number, b.pan_number, b.fssai_number, b.email, b.website,
          b.city, b.state, b.pincode, b.logo_url, b.print_logo,
          b.bill_prefix, b.bill_footer_note, b.bill_settings,
          b.gst_enabled, b.default_sac_code,
          b.round_off_enabled, b.show_item_no, b.quotations_enabled,
          b.staff_can_edit_price,
          b.batch_tracking_enabled, b.staff_see_cost,
          b.store_enabled, b.store_token,
          b.store_delivery_enabled, b.store_delivery_charge,
          b.store_payment_qr_url, b.store_upi_id,
          b.store_advance_percent, b.store_payment_required,
          b.created_at,
          u.name  AS owner_name,
          u.phone AS owner_phone
        FROM businesses b
        LEFT JOIN users u ON u.id = @user_id
        WHERE b.id = @id
      `);

    if (result.recordset.length === 0) {
      return res.status(404).json({ error: 'Business not found' });
    }

    const row = result.recordset[0];
    const formatted = _formatBusiness(row);
    // Owner account info — shown read-only in the app (not editable here).
    formatted.owner_name = row.owner_name || null;
    formatted.owner_phone = row.owner_phone || null;
    return res.json(formatted);
  } catch (err) {
    logger.error({ err }, 'Get business profile error');
    return res.status(500).json({ error: 'Failed to fetch business profile' });
  }
});

// ---------------------------------------------------------------------------
// GET /api/businesses/store-link/check?slug=my-shop
// Is this store link free? Owner-only, read-only, cheap — the app calls it as
// the owner types, so it answers with a reason rather than just a boolean.
//
// This is advisory: PUT /profile re-runs exactly the same two checks before it
// writes, so a link taken between the check and the save is still refused.
// ---------------------------------------------------------------------------
router.get('/store-link/check', requireAuth, ownerOnly, async (req, res) => {
  const slug = String(req.query.slug ?? '').trim();
  const invalid = validateSlug(slug);
  if (invalid) return res.json({ available: false, error: invalid });

  try {
    await poolConnect;
    const free = await isSlugAvailable(
      pool.request(), slug, req.user.business_id);
    return res.json({
      available: free,
      error: free ? null : 'That link is already taken',
    });
  } catch (err) {
    logger.error({ err }, 'Store link availability check error');
    return res.status(500).json({ error: 'Failed to check link availability' });
  }
});

// ---------------------------------------------------------------------------
// PUT /api/businesses/profile
// Updates editable business profile fields.
// Owner-only. Business type and is_verified are immutable via this endpoint.
// ---------------------------------------------------------------------------
router.put('/profile', requireAuth, ownerOnly, async (req, res) => {
  const {
    name,
    address,
    phone,
    email,
    website,
    city,
    state,
    pincode,
    gst_number,
    pan_number,
    fssai_number,
    logo_url,
    print_logo,
    bill_prefix,
    bill_footer_note,
    bill_settings,
    self_order_enabled,
    inventory_enabled,
    warranty_enabled,
    has_barcode_scanner,
    gst_enabled,
    default_sac_code,
    round_off_enabled,
    show_item_no,
    quotations_enabled,
    staff_can_edit_price,
    batch_tracking_enabled,
    staff_see_cost,
    store_enabled,
    store_delivery_enabled,
    store_delivery_charge,
    store_advance_percent,
    store_payment_required,
    store_upi_id,
    store_token,
  } = req.body;

  // ── Validation ────────────────────────────────────────────────────────────

  if (name !== undefined && (!name || name.trim().length === 0)) {
    return res.status(400).json({ error: 'Business name cannot be empty' });
  }
  if (phone !== undefined && !isBusinessPhone(phone)) {
    return res.status(400).json({ error: 'Enter a 10-digit mobile number, or a landline with its STD code' });
  }
  if (email !== undefined && email !== null && email !== '') {
    // Simple RFC-ish check: local@domain.tld
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      return res.status(400).json({ error: 'Invalid email address' });
    }
  }
  if (gst_number !== undefined && gst_number !== null && gst_number !== '') {
    if (!GSTIN_RE.test(gst_number)) {
      return res.status(400).json({ error: 'Invalid GSTIN format (e.g. 27ABCDE1234F1Z5)' });
    }
  }
  if (pan_number !== undefined && pan_number !== null && pan_number !== '') {
    if (!PAN_RE.test(pan_number)) {
      return res.status(400).json({ error: 'Invalid PAN format (e.g. ABCDE1234F)' });
    }
  }
  if (fssai_number !== undefined && fssai_number !== null && fssai_number !== '') {
    if (!FSSAI_RE.test(fssai_number)) {
      return res.status(400).json({ error: 'Invalid FSSAI number — must be exactly 14 digits' });
    }
  }
  if (pincode !== undefined && pincode !== null && pincode !== '') {
    if (!PIN_RE.test(pincode)) {
      return res.status(400).json({ error: 'Invalid pincode — must be 6 digits' });
    }
  }
  if (bill_prefix !== undefined && bill_prefix !== null) {
    const trimmed = bill_prefix.trim();
    if (trimmed.length === 0 || trimmed.length > 10) {
      return res.status(400).json({ error: 'Bill prefix must be 1–10 characters' });
    }
    if (!/^[A-Za-z0-9\-/]+$/.test(trimmed)) {
      return res.status(400).json({ error: 'Bill prefix may only contain letters, numbers, hyphens, or slashes' });
    }
  }
  if (bill_footer_note !== undefined && bill_footer_note !== null &&
      bill_footer_note.length > 500) {
    return res.status(400).json({ error: 'Bill footer note must be 500 characters or less' });
  }
  // Print settings arrive as an object and are stored as JSON text.
  let billSettingsText;
  if (bill_settings !== undefined) {
    const r = billSettings.normalize(bill_settings);
    if (r.error) return res.status(400).json({ error: r.error });
    billSettingsText = r.value;
  }
  // Online store money knobs. Clamping is NOT enough here — a bad advance % or a
  // negative delivery charge would be quoted to real customers on a public page.
  if (store_advance_percent !== undefined && store_advance_percent !== null) {
    const pct = Number(store_advance_percent);
    if (!Number.isFinite(pct) || pct < 0 || pct > 100) {
      return res.status(400).json({ error: 'Advance percent must be between 0 and 100' });
    }
  }
  if (store_delivery_charge !== undefined && store_delivery_charge !== null) {
    const amt = Number(store_delivery_charge);
    if (!Number.isFinite(amt) || amt < 0 || amt > 99999.99) {
      return res.status(400).json({ error: 'Delivery charge must be between 0 and 99999.99' });
    }
  }
  // A malformed VPA is worse than none: checkout would show a "Pay" button that
  // opens the customer's UPI app on an address that does not exist.
  if (store_upi_id !== undefined && store_upi_id !== null && store_upi_id !== '') {
    if (!UPI_RE.test(String(store_upi_id).trim())) {
      return res.status(400).json({ error: 'Invalid UPI ID (e.g. shopname@okhdfcbank)' });
    }
  }
  // No "at least one fulfilment mode" check is needed: pickup has no switch and
  // is always available, so a store can never be left with no way to hand an
  // order over.

  // ── Build dynamic SET clause ──────────────────────────────────────────────

  // Only update fields that were explicitly sent in the request body.
  const updatable = {
    name,
    address,
    phone,
    email,
    website,
    city,
    state,
    pincode,
    gst_number,
    pan_number,
    fssai_number,
    logo_url,
    print_logo,
    bill_prefix,
    bill_footer_note,
    bill_settings: billSettingsText,
    self_order_enabled,
    inventory_enabled,
    warranty_enabled,
    has_barcode_scanner,
    gst_enabled,
    default_sac_code,
    round_off_enabled,
    show_item_no,
    quotations_enabled,
    staff_can_edit_price,
    batch_tracking_enabled,
    staff_see_cost,
    store_enabled,
    store_delivery_enabled,
    store_delivery_charge,
    store_advance_percent,
    store_payment_required,
    store_upi_id,
  };

  // store_token is deliberately NOT in `updatable`: it is validated and
  // uniqueness-checked further down and pushed onto `fields` there, so routing
  // it through the generic path would skip both. It still counts as something
  // to update, otherwise changing only the store link would 400 here.
  const fields = Object.entries(updatable).filter(([, v]) => v !== undefined);
  if (fields.length === 0 && store_token === undefined) {
    return res.status(400).json({ error: 'No fields provided to update' });
  }

  try {
    await poolConnect;

    // Snapshot old values for audit (only the fields being changed)
    const oldResult = await pool.request()
      .input('id', sql.UniqueIdentifier, req.user.business_id)
      .query(`
        SELECT
          name, address, phone, email, website,
          city, state, pincode, gst_number, pan_number, fssai_number,
          logo_url, print_logo, bill_prefix, bill_footer_note, bill_settings,
          gst_enabled, default_sac_code, round_off_enabled, show_item_no, quotations_enabled,
          staff_can_edit_price,
          inventory_enabled, batch_tracking_enabled,
          store_enabled, store_delivery_enabled,
          store_delivery_charge, store_advance_percent, store_payment_required,
          store_upi_id,
          -- Not editable via the payload, but a rename rewrites it, so the
          -- audit diff needs the old value to show the link that changed.
          store_token
        FROM businesses WHERE id = @id
      `);

    if (oldResult.recordset.length === 0) {
      return res.status(404).json({ error: 'Business not found' });
    }

    const old = oldResult.recordset[0];

    // Batches split tracked stock, so there is nothing to batch without it.
    const inventoryOn = inventory_enabled !== undefined
      ? !!inventory_enabled : !!old.inventory_enabled;
    if (batch_tracking_enabled === true && !inventoryOn) {
      return res.status(400).json({ error: 'Turn on inventory before maintaining batches' });
    }
    // Batches split tracked stock: inventory going off takes them with it, so
    // they don't sit "on" but dead. Only touches a shop that had them on.
    if (inventory_enabled === false && old.batch_tracking_enabled
        && !fields.some(([k]) => k === 'batch_tracking_enabled')) {
      fields.push(['batch_tracking_enabled', false]);
    }

    // Check GSTIN uniqueness (only when changing it)
    if (gst_number !== undefined && gst_number !== null && gst_number !== '' &&
        gst_number !== old.gst_number) {
      const dupCheck = await pool.request()
        .input('gst', sql.NVarChar(15), gst_number)
        .input('id',  sql.UniqueIdentifier, req.user.business_id)
        .query(`
          SELECT 1 FROM businesses
          WHERE gst_number = @gst AND id != @id
        `);
      if (dupCheck.recordset.length > 0) {
        return res.status(409).json({ error: 'This GSTIN is already registered with another business' });
      }
    }

    // GST can only be switched ON when the business has a GSTIN — a tax invoice
    // must carry one, so enabling it without would print a non-compliant bill.
    // The effective GSTIN is the one being set in THIS request when present,
    // otherwise whatever is already stored (so toggling GST on with an existing
    // GSTIN still works, and clearing the GSTIN in the same request is caught).
    if (gst_enabled === true) {
      const effectiveGstin = gst_number !== undefined
        ? (gst_number || '')
        : (old.gst_number || '');
      if (!effectiveGstin) {
        return res.status(400).json({
          error: 'Add your GSTIN before turning on GST',
        });
      }
    }

    // Clearing the GSTIN must also turn GST off, otherwise the business would be
    // left issuing tax invoices with no GSTIN to print on them. Force the flag
    // off in the same UPDATE unless the caller already set it explicitly.
    const clearingGstin =
      gst_number !== undefined && !gst_number && !!old.gst_number;
    if (clearingGstin && gst_enabled === undefined && old.gst_enabled) {
      fields.push(['gst_enabled', false]);
    }

    // ── The public store link ────────────────────────────────────────────────
    //
    // Two ways it can change, and an owner-chosen one always wins:
    //
    //  1. The owner typed a link of their own. Validated and claimed here, on
    //     the same checks GET /store-link/check runs — that endpoint is only
    //     advisory, since a link can be taken in between checking and saving.
    //  2. Nobody ever chose one, and the shop is being renamed. Then the link
    //     follows the name so it never reads as the old shop.
    //
    // looksAutoDerived() is what separates the two without needing a "custom
    // link" column: a link we generated is always slugify(name), that plus a
    // numeric suffix, or a random fallback token.
    if (store_token !== undefined) {
      const wanted = String(store_token).trim().toLowerCase();
      if (wanted !== (old.store_token ?? '').toLowerCase()) {
        const invalid = validateSlug(wanted);
        if (invalid) return res.status(400).json({ error: invalid });
        const free = await isSlugAvailable(
          pool.request(), wanted, req.user.business_id);
        if (!free) {
          return res.status(409).json({ error: 'That link is already taken' });
        }
        fields.push(['store_token', wanted]);
      }
    } else if (name !== undefined && name.trim() && name.trim() !== old.name &&
               looksAutoDerived(old.store_token, old.name)) {
      fields.push([
        'store_token',
        await uniqueStoreToken(pool.request(), name.trim(), req.user.business_id),
      ]);
    }

    // Re-saving the link you already have leaves nothing to write. Skip the
    // UPDATE (an empty SET is a syntax error) and fall through to returning the
    // current row, so the caller still gets a normal 200 with the profile.
    if (fields.length === 0) {
      const same = await pool.request()
        .input('id', sql.UniqueIdentifier, req.user.business_id)
        .query(`SELECT ${PROFILE_COLUMNS} FROM businesses WHERE id = @id`);
      return res.json(_formatBusiness(same.recordset[0]));
    }

    // Build parameterised UPDATE
    const req2 = pool.request();
    req2.input('id', sql.UniqueIdentifier, req.user.business_id);

    const setClauses = fields.map(([key, value]) => {
      const sqlType = _sqlTypeFor(key);
      // BIT columns take a normalised 0/1; text columns treat '' as NULL.
      const isBit = key === 'self_order_enabled' ||
          key === 'inventory_enabled' || key === 'warranty_enabled' || key === 'has_barcode_scanner' ||
          key === 'gst_enabled' || key === 'round_off_enabled' ||
          key === 'show_item_no' || key === 'quotations_enabled' ||
          key === 'staff_can_edit_price' || key === 'batch_tracking_enabled' ||
          key === 'staff_see_cost' ||
          key === 'store_enabled' || key === 'store_delivery_enabled' ||
          key === 'store_payment_required';
      const normalised = isBit
        ? (value ? 1 : 0)
        : (value === '' ? null : value);
      req2.input(key, sqlType, normalised);
      return `${key} = @${key}`;
    });

    await req2.query(`
      UPDATE businesses
      SET ${setClauses.join(', ')}
      WHERE id = @id
    `);

    // Fetch updated row to return
    const updated = await pool.request()
      .input('id', sql.UniqueIdentifier, req.user.business_id)
      .query(`SELECT ${PROFILE_COLUMNS} FROM businesses WHERE id = @id`);

    const newBusiness = _formatBusiness(updated.recordset[0]);

    // Switched on again after a spell off: sales in between took no batch
    // stock, so trim every batch back to what is really on the shelf.
    if (newBusiness.batch_tracking_enabled && !old.batch_tracking_enabled) {
      await batches.reconcile(() => pool.request(), req.user.business_id);
    }

    // Audit — only the changed fields
    const oldSnapshot = {};
    const newSnapshot = {};
    for (const [key] of fields) {
      oldSnapshot[key] = key === 'bill_settings'
        ? billSettings.parse(old[key])
        : (old[key] ?? null);
      newSnapshot[key] = (newBusiness[key] ?? null);
    }

    audit.logBusinessProfileUpdated(
      { user_id: req.user.user_id, user_name: req.user.name, business_id: req.user.business_id },
      oldSnapshot,
      newSnapshot,
    );

    // Other devices of this business re-read their settings (Billing Setup,
    // GST, …) now instead of on their next open.
    broadcast(req.user.business_id, { type: 'settings' });

    return res.json(newBusiness);
  } catch (err) {
    logger.error({ err }, 'Update business profile error');
    return res.status(500).json({ error: 'Failed to update business profile' });
  }
});

// ---------------------------------------------------------------------------
// Online-store payment QR. The shop uploads its OWN UPI QR image; the customer
// page shows it at checkout and the customer pays into the shop's account
// directly. We never touch the money, which is why there is no gateway here and
// why the transaction reference the customer types can only ever be 'claimed'.
//
// Same shape as the item-photo route (routes/items.js): raw JPEG body, magic
// bytes checked, filename is the id, cache-busting ?v= on the stored URL.
// ---------------------------------------------------------------------------
const STORE_QR_DIR = path.join(__dirname, '..', '..', 'uploads', 'store');
try { fs.mkdirSync(STORE_QR_DIR, { recursive: true }); } catch (_) {}

// A JPEG always starts with the SOI marker FF D8 FF. Anything else is rejected
// so a client cannot drop arbitrary bytes onto disk.
function isJpeg(buf) {
  return Buffer.isBuffer(buf) && buf.length > 3 &&
    buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff;
}

// Scoped to this route only, so the global JSON parser is untouched.
const jpegBody = express.raw({ type: 'image/jpeg', limit: '2mb' });

// PUT /api/businesses/store-qr — replace the payment QR. Body is the JPEG bytes.
router.put('/store-qr', requireAuth, ownerOnly, jpegBody, async (req, res) => {
  if (!isJpeg(req.body)) {
    return res.status(400).json({ error: 'A JPEG image body is required' });
  }
  try {
    await poolConnect;
    const fileName = `${req.user.business_id}.jpg`;
    await fs.promises.writeFile(path.join(STORE_QR_DIR, fileName), req.body);
    const qrUrl = `/media/store/${fileName}?v=${Date.now()}`;

    await pool.request()
      .input('id', sql.UniqueIdentifier, req.user.business_id)
      .input('url', sql.NVarChar(500), qrUrl)
      .query('UPDATE businesses SET store_payment_qr_url = @url WHERE id = @id');

    return res.json({ store_payment_qr_url: qrUrl });
  } catch (err) {
    logger.error({ err }, 'Upload store payment QR error');
    return res.status(500).json({ error: 'Failed to save the payment QR' });
  }
});

// DELETE /api/businesses/store-qr — remove it. The file is left on disk; the
// URL is what the customer page reads, and clearing it is the whole effect.
router.delete('/store-qr', requireAuth, ownerOnly, async (req, res) => {
  try {
    await poolConnect;
    await pool.request()
      .input('id', sql.UniqueIdentifier, req.user.business_id)
      .query('UPDATE businesses SET store_payment_qr_url = NULL WHERE id = @id');
    return res.json({ store_payment_qr_url: null });
  } catch (err) {
    logger.error({ err }, 'Delete store payment QR error');
    return res.status(500).json({ error: 'Failed to remove the payment QR' });
  }
});

// ---------------------------------------------------------------------------
// Shop logo. Same shape as the payment QR above. Uploading only stores it —
// whether it prints on bills is the separate print_logo flag (PUT /profile).
// ---------------------------------------------------------------------------
const LOGO_DIR = path.join(__dirname, '..', '..', 'uploads', 'logo');
try { fs.mkdirSync(LOGO_DIR, { recursive: true }); } catch (_) {}

// PUT /api/businesses/logo — replace the logo. Body is the JPEG bytes.
router.put('/logo', requireAuth, ownerOnly, jpegBody, async (req, res) => {
  if (!isJpeg(req.body)) {
    return res.status(400).json({ error: 'A JPEG image body is required' });
  }
  try {
    await poolConnect;
    const fileName = `${req.user.business_id}.jpg`;
    await fs.promises.writeFile(path.join(LOGO_DIR, fileName), req.body);
    const logoUrl = `/media/logo/${fileName}?v=${Date.now()}`;

    await pool.request()
      .input('id', sql.UniqueIdentifier, req.user.business_id)
      .input('url', sql.NVarChar(1000), logoUrl)
      .query('UPDATE businesses SET logo_url = @url WHERE id = @id');

    return res.json({ logo_url: logoUrl });
  } catch (err) {
    logger.error({ err }, 'Upload logo error');
    return res.status(500).json({ error: 'Failed to save the logo' });
  }
});

// DELETE /api/businesses/logo — remove it (file left on disk, like the QR).
router.delete('/logo', requireAuth, ownerOnly, async (req, res) => {
  try {
    await poolConnect;
    await pool.request()
      .input('id', sql.UniqueIdentifier, req.user.business_id)
      .query('UPDATE businesses SET logo_url = NULL WHERE id = @id');
    return res.json({ logo_url: null });
  } catch (err) {
    logger.error({ err }, 'Delete logo error');
    return res.status(500).json({ error: 'Failed to remove the logo' });
  }
});

// PUT /api/businesses/prefs — shop-wide app preferences (businessPrefs.js).
// Only the keys sent are changed. Returns all of them, as saved.
router.put('/prefs', requireAuth, async (req, res) => {
  const r = businessPrefs.normalize(req.body, req.user.role);
  if (r.error) return res.status(r.status).json({ error: r.error });
  try {
    await poolConnect;
    const q = pool.request().input('id', sql.UniqueIdentifier, req.user.business_id);
    for (const [col, type, value] of r.cols) q.input(col, type, value);
    const result = await q.query(`
      UPDATE businesses SET ${r.cols.map(([col]) => `${col} = @${col}`).join(', ')}
      OUTPUT INSERTED.major_category_order, INSERTED.paper_size,
             INSERTED.kitchen_paper_size, INSERTED.kitchen_auto_print
      WHERE id = @id`);
    const row = result.recordset && result.recordset[0];
    if (!row) return res.status(404).json({ error: 'Business not found' });
    return res.json(businessPrefs.parse(row));
  } catch (err) {
    logger.error({ err }, 'Save business prefs error');
    return res.status(500).json({ error: 'Failed to save settings' });
  }
});

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

function _formatBusiness(row) {
  return {
    id:                  row.id,
    name:                row.name,
    business_type:       row.business_type,
    address:             row.address ?? null,
    phone:               row.phone,
    inventory_enabled:   !!row.inventory_enabled,
    warranty_enabled:    !!row.warranty_enabled,
    has_barcode_scanner: !!row.has_barcode_scanner,
    self_order_enabled:  !!row.self_order_enabled,
    gst_number:          row.gst_number ?? null,
    pan_number:          row.pan_number ?? null,
    fssai_number:        row.fssai_number ?? null,
    email:               row.email ?? null,
    website:             row.website ?? null,
    city:                row.city ?? null,
    state:               row.state ?? null,
    pincode:             row.pincode ?? null,
    logo_url:            row.logo_url ?? null,
    print_logo:          !!row.print_logo,
    bill_prefix:         row.bill_prefix ?? 'INV',
    bill_footer_note:    row.bill_footer_note ?? null,
    bill_settings:       billSettings.parse(row.bill_settings),
    gst_enabled:         !!row.gst_enabled,
    default_sac_code:    row.default_sac_code ?? null,
    round_off_enabled:   !!row.round_off_enabled,
    show_item_no:        !!row.show_item_no,
    quotations_enabled:  !!row.quotations_enabled,
    staff_can_edit_price: !!row.staff_can_edit_price,
    batch_tracking_enabled: !!row.batch_tracking_enabled,
    // Absent (older row) = allowed, today's behaviour.
    staff_see_cost: row.staff_see_cost !== false && row.staff_see_cost !== 0,
    // Online store. store_token is never settable from the profile payload —
    // the server derives it from the business name (see src/storeToken.js) at
    // sign-up and again whenever the name changes.
    store_enabled:          !!row.store_enabled,
    store_token:            row.store_token ?? null,
    store_delivery_enabled: !!row.store_delivery_enabled,
    store_delivery_charge:  Number(row.store_delivery_charge) || 0,
    store_payment_qr_url:   row.store_payment_qr_url ?? null,
    store_upi_id:           row.store_upi_id ?? null,
    store_advance_percent:  Number(row.store_advance_percent) || 0,
    store_payment_required: !!row.store_payment_required,
    created_at:          row.created_at,
  };
}

/** Maps column name to the correct mssql type for parameterised queries. */
function _sqlTypeFor(key) {
  const map = {
    name:             sql.NVarChar(200),
    address:          sql.NVarChar(500),
    phone:            sql.NVarChar(20),
    email:            sql.NVarChar(200),
    website:          sql.NVarChar(500),
    city:             sql.NVarChar(100),
    state:            sql.NVarChar(100),
    pincode:          sql.NVarChar(10),
    gst_number:       sql.NVarChar(15),
    pan_number:       sql.NVarChar(10),
    fssai_number:     sql.NVarChar(20),
    logo_url:         sql.NVarChar(1000),
    print_logo:       sql.Bit,
    bill_prefix:      sql.NVarChar(10),
    bill_footer_note: sql.NVarChar(500),
    bill_settings:    sql.NVarChar(2000),
    self_order_enabled: sql.Bit,
    inventory_enabled: sql.Bit,
    warranty_enabled: sql.Bit,
    has_barcode_scanner: sql.Bit,
    gst_enabled:       sql.Bit,
    default_sac_code:  sql.NVarChar(10),
    round_off_enabled: sql.Bit,
    show_item_no:      sql.Bit,
    quotations_enabled: sql.Bit,
    staff_can_edit_price: sql.Bit,
    batch_tracking_enabled: sql.Bit,
    staff_see_cost: sql.Bit,
    store_enabled:          sql.Bit,
    store_delivery_enabled: sql.Bit,
    store_delivery_charge:  sql.Decimal(10, 2),
    store_advance_percent:  sql.Decimal(5, 2),
    store_upi_id:           sql.NVarChar(100),
    store_payment_required: sql.Bit,
    // Not settable from the payload — the server re-derives it from the name
    // on rename (see PUT /profile), and this is the type it writes with.
    store_token:            sql.NVarChar(32),
  };
  return map[key] ?? sql.NVarChar(500);
}

module.exports = router;
