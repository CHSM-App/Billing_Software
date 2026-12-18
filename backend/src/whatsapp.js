/*
 * WhatsApp Messaging Service
 *
 * Bill links, OTPs and the admin alerts (onboarding, demo) go through Meta's
 * WhatsApp Cloud API with the templates approved on Vittam's WABA (WA_* in
 * .env). Customer campaigns still go through SMSala (https://api2.smsala.com)
 * until a Meta template exists for them.
 *
 * Set WHATSAPP_ENABLED=true in .env to activate.
 * Failures are logged but never throw — they must not break the main request flow.
 *
 * OTP sends (sent / failed / skipped) are recorded in whatsapp_otp_log.
 */

const https  = require('https')
const crypto = require('crypto')
const { pool, poolConnect, sql } = require('./db')
const logger = require('./logger')

// SMSala token — campaigns only now.
const API_TOKEN           = process.env.WHATSAPP_API_TOKEN        || ''
const ENABLED             = process.env.WHATSAPP_ENABLED === 'true'
const ADMIN_PHONE         = process.env.WHATSAPP_ADMIN_PHONE        || ''

// Meta templates, as approved in WhatsApp Manager (names and params are fixed
// there). All named-param except the OTP one, which is an AUTHENTICATION
// template shared with QLess: "OTP Code: {{1}}. This is your OTP code for {{2}}."
const TEMPLATES = {
  bill:       { name: 'vittam_bill_link',  lang: 'en' },
  onboarding: { name: 'vittam_onboarding', lang: 'en' },
  demo:       { name: 'vittam_demo',       lang: 'en' },
  otp:        { name: 'qless_otp',         lang: 'en_US' },
}

// OTP config
const OTP_EXPIRY_MINUTES = 10
const OTP_LENGTH         = 6

// ─────────────────────────────────────────────────────────────────────────────
// HTTP helper — POST to api2.smsala.com, JSON or form-encoded
//
// TIMEOUT: https.request has none by default, so a hung SMSala response used
// to wait indefinitely — which is what made sending a bill over WhatsApp feel
// like it could take forever, with no error and no way out. 10s is generous
// for a single template send; anything slower fails fast so the caller can
// show an error instead of leaving the cashier staring at a frozen action.
//
// Node's `timeout` option is an IDLE-socket timeout (no send/receive activity
// for that long), not a hard cap on total request time — the right primitive
// here since SMSala returns one JSON body in a single burst, not a stream.
// destroy(err) below also fires the 'error' listener, so there is only one
// reject path, not two racing.
// ─────────────────────────────────────────────────────────────────────────────

const REQUEST_TIMEOUT_MS = 10000

function httpPost(path, payload, contentType) {
  return new Promise((resolve, reject) => {
    const options = {
      hostname: 'api2.smsala.com',
      path,
      method: 'POST',
      headers: {
        'Content-Type':   contentType,
        'Content-Length': Buffer.byteLength(payload),
      },
      timeout: REQUEST_TIMEOUT_MS,
    }
    const req = https.request(options, res => {
      let data = ''
      res.on('data', chunk => { data += chunk })
      res.on('end', () => {
        try { resolve(JSON.parse(data)) }
        catch { resolve({ raw: data }) }
      })
    })
    req.on('timeout', () => {
      req.destroy(new Error(`Request to ${path} timed out after ${REQUEST_TIMEOUT_MS}ms`))
    })
    req.on('error', reject)
    req.write(payload)
    req.end()
  })
}

// ─────────────────────────────────────────────────────────────────────────────
// metaSend — one template message through the WhatsApp Cloud API.
// Returns { sent:true, campaignId:<wamid> } or { sent:false, error }; never
// throws. Same 10s cap as httpPost. Config is read per call so tests (and a
// .env edit + restart) need nothing special.
// ─────────────────────────────────────────────────────────────────────────────

async function metaSend(to, template, components) {
  const version = process.env.WA_API_VERSION || 'v25.0'
  const phoneId = process.env.WA_PHONE_NUMBER_ID || ''
  const token   = process.env.WA_TOKEN || ''
  if (!phoneId || !token) return { sent: false, error: 'WhatsApp (Meta) not configured' }
  try {
    const res = await fetch(`https://graph.facebook.com/${version}/${phoneId}/messages`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        messaging_product: 'whatsapp',
        to,
        type: 'template',
        template: { name: template.name, language: { code: template.lang }, components },
      }),
      signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
    })
    const json = await res.json().catch(() => ({}))
    const id = json.messages && json.messages[0] && json.messages[0].id
    if (res.ok && id) return { sent: true, campaignId: id }
    return { sent: false, error: (json.error && json.error.message) || `Meta API HTTP ${res.status}` }
  } catch (err) {
    return { sent: false, error: err.message }
  }
}

// Meta rejects a template variable that is empty or holds newlines/tabs or
// more than four spaces in a row.
function waText(v) {
  return String(v ?? '')
    .replace(/\s*[\r\n\t]+\s*/g, ' · ')
    .replace(/ {4,}/g, '   ')
    .trim() || '-'
}

/** { param_name: value } → the body component of a named-param template. */
function namedBody(params) {
  return [{
    type: 'body',
    parameters: Object.entries(params).map(([parameter_name, v]) =>
      ({ type: 'text', parameter_name, text: waText(v) })),
  }]
}

// ─────────────────────────────────────────────────────────────────────────────
// Phone normaliser — returns "91XXXXXXXXXX" or null
// ─────────────────────────────────────────────────────────────────────────────

function normalisePhone(raw) {
  if (!raw) return null
  const digits = String(raw).replace(/\D/g, '')
  if (digits.length === 10)                                return `91${digits}`
  if (digits.length === 12 && digits.startsWith('91'))     return digits
  if (digits.length === 11 && digits.startsWith('0'))      return `91${digits.slice(1)}`
  return null
}

// ─────────────────────────────────────────────────────────────────────────────
// OTP generator
// ─────────────────────────────────────────────────────────────────────────────

function generateOtp() {
  // Cryptographically random 6-digit OTP (000000 – 999999)
  const buf = crypto.randomBytes(4)
  const num = buf.readUInt32BE(0) % 1_000_000
  return String(num).padStart(OTP_LENGTH, '0')
}

// ─────────────────────────────────────────────────────────────────────────────
// DB helpers
// ─────────────────────────────────────────────────────────────────────────────

async function saveOtp(phone, otpCode, purpose) {
  await poolConnect
  const otpHash  = crypto.createHash('sha256').update(otpCode).digest('hex')
  const expiresAt = new Date(Date.now() + OTP_EXPIRY_MINUTES * 60 * 1000)

  // Invalidate any previous unused OTPs for this phone+purpose
  await pool.request()
    .input('phone',   sql.NVarChar(20), phone)
    .input('purpose', sql.NVarChar(20), purpose)
    .query(`
      UPDATE whatsapp_otp_log
      SET used = 1
      WHERE phone = @phone AND purpose = @purpose AND used = 0
    `)

  await pool.request()
    .input('phone',      sql.NVarChar(20),  phone)
    .input('purpose',    sql.NVarChar(20),  purpose)
    .input('otp_hash',   sql.NVarChar(64),  otpHash)
    .input('expires_at', sql.DateTime2,     expiresAt)
    .query(`
      INSERT INTO whatsapp_otp_log (phone, purpose, otp_hash, expires_at)
      VALUES (@phone, @purpose, @otp_hash, @expires_at)
    `)
}

async function logSendResult(phone, purpose, status, campaignId, errorDetail) {
  try {
    await pool.request()
      .input('phone',        sql.NVarChar(20),   phone        || null)
      .input('purpose',      sql.NVarChar(20),   purpose      || null)
      .input('status',       sql.NVarChar(20),   status       || 'sent')
      .input('campaign_id',  sql.NVarChar(100),  campaignId   ? String(campaignId) : null)
      .input('error_detail', sql.NVarChar(500),  errorDetail  || null)
      .query(`
        UPDATE TOP(1) whatsapp_otp_log
        SET status = @status, campaign_id = @campaign_id, error_detail = @error_detail
        WHERE phone = @phone AND purpose = @purpose
          AND created_at = (
            SELECT MAX(created_at) FROM whatsapp_otp_log
            WHERE phone = @phone AND purpose = @purpose
          )
      `)
  } catch (e) {
    logger.warn({ err: e }, '[WhatsApp] DB log update failed')
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// sendOtp — generates, stores, and delivers the OTP via WhatsApp
//
// purpose: 'register' | 'forgot_pin'
// Returns: { sent: true } on success, throws on hard failure
// ─────────────────────────────────────────────────────────────────────────────

async function sendOtp(phone, purpose) {
  const normPhone = normalisePhone(phone)
  if (!normPhone) throw new Error('Invalid phone number.')

  if (!ENABLED) {
    // In dev/test mode, still generate + store the OTP so verify works,
    // just skip the actual WhatsApp delivery.
    const otpCode = generateOtp()
    await saveOtp(normPhone, otpCode, purpose)
    logger.info(`[WhatsApp] Disabled — OTP for ${normPhone} (${purpose}): ${otpCode}`)
    // Return the OTP in dev so it can be used without a real phone
    // Only when NODE_ENV says development in so many words. "Anything but
    // production" leaked the code to every caller of a misconfigured server —
    // and with it a PIN reset of any account.
    return { sent: false, dev_otp: process.env.NODE_ENV === 'development' ? otpCode : undefined }
  }

  const otpCode = generateOtp()
  await saveOtp(normPhone, otpCode, purpose)

  // Authentication template: positional body params, and the copy-code
  // button's URL param must carry the code too or Meta rejects the send.
  // Each param is capped at 15 characters ("Vittam PIN reset", 16, failed
  // with #132018).
  const result = await metaSend(normPhone, TEMPLATES.otp, [
    { type: 'body', parameters: [
      { type: 'text', text: otpCode },
      { type: 'text', text: purpose === 'forgot_pin' ? 'PIN reset' : 'Vittam login' },
    ] },
    { type: 'button', sub_type: 'url', index: '0', parameters: [{ type: 'text', text: otpCode }] },
  ])
  await logSendResult(normPhone, purpose, result.sent ? 'sent' : 'failed',
    result.campaignId, result.sent ? null : result.error)

  if (!result.sent) {
    logger.warn(`[WhatsApp] OTP to ${normPhone} (${purpose}) failed: ${result.error}`)
    throw new Error('Failed to send OTP. Please try again.')
  }

  logger.info(`[WhatsApp] OTP sent to ${normPhone} (${purpose}) — MessageId: ${result.campaignId}`)
  return { sent: true }
}

// ─────────────────────────────────────────────────────────────────────────────
// verifyOtp — checks OTP and marks it used on success
//
// Returns true if valid, false if wrong/expired/already-used
// ─────────────────────────────────────────────────────────────────────────────

// Wrong guesses one OTP survives before it is retired (migration 069). The
// per-IP verify limiter alone let guesses from many IPs add up against the same
// 6-digit code; this caps the code itself.
const MAX_OTP_ATTEMPTS = 5

async function verifyOtp(phone, otpCode, purpose) {
  const normPhone = normalisePhone(phone)
  if (!normPhone) return false

  await poolConnect
  const otpHash = crypto.createHash('sha256').update(String(otpCode)).digest('hex')

  // saveOtp retires older codes, so there is at most one live code per
  // phone + purpose — the one every guess counts against.
  const result = await pool.request()
    .input('phone',      sql.NVarChar(20), normPhone)
    .input('purpose',    sql.NVarChar(20), purpose)
    .input('now',        sql.DateTime2,    new Date())
    .query(`
      SELECT TOP 1 id, otp_hash FROM whatsapp_otp_log
      WHERE phone     = @phone
        AND purpose   = @purpose
        AND used      = 0
        AND expires_at > @now
      ORDER BY created_at DESC
    `)

  const live = result.recordset[0]
  if (!live) return false

  const match = live.otp_hash.length === otpHash.length &&
    crypto.timingSafeEqual(Buffer.from(live.otp_hash), Buffer.from(otpHash))

  if (!match) {
    // Atomic count; the guess that reaches the cap also retires the code.
    await pool.request()
      .input('id',  sql.UniqueIdentifier, live.id)
      .input('max', sql.Int,              MAX_OTP_ATTEMPTS)
      .query(`
        UPDATE whatsapp_otp_log
        SET attempts = ISNULL(attempts, 0) + 1,
            used = CASE WHEN ISNULL(attempts, 0) + 1 >= @max THEN 1 ELSE used END
        WHERE id = @id AND used = 0
      `)
    return false
  }

  // Consume it — but only while still under the cap, so a burst of parallel
  // wrong guesses that retired the code cannot be raced by a right one.
  const used = await pool.request()
    .input('id',  sql.UniqueIdentifier, live.id)
    .input('max', sql.Int,              MAX_OTP_ATTEMPTS)
    .query(`
      UPDATE whatsapp_otp_log SET used = 1
      WHERE id = @id AND used = 0 AND ISNULL(attempts, 0) < @max
    `)

  return used.rowsAffected[0] > 0
}

// ─────────────────────────────────────────────────────────────────────────────
// Form-encoded POST (used by SendMessage) — shares httpPost's timeout above.
// ─────────────────────────────────────────────────────────────────────────────

function postForm(path, body) {
  const payload = Object.entries(body)
    .map(([k, v]) => `${encodeURIComponent(k)}=${encodeURIComponent(v)}`)
    .join('&')
  return httpPost(path, payload, 'application/x-www-form-urlencoded')
}

// ─────────────────────────────────────────────────────────────────────────────
// sendBillLink — sends a receipt URL to a customer via WhatsApp template
//
// Template vittam_bill_link: {{store_name}} {{bill_number}} {{bill_link}}
//
// Never throws — failures are logged and returned as { sent: false, error }.
// ─────────────────────────────────────────────────────────────────────────────

async function sendBillLink({ phone, shopName, billNumber, receiptUrl }) {
  const normPhone = normalisePhone(phone)
  if (!normPhone) return { sent: false, error: 'Invalid phone number' }

  if (!ENABLED) {
    logger.info(`[WhatsApp] Disabled — would send receipt link for #${billNumber} to ${normPhone}`)
    return { sent: false, skipped: true }
  }

  const result = await metaSend(normPhone, TEMPLATES.bill, namedBody({
    store_name:  shopName,
    bill_number: billNumber,
    bill_link:   receiptUrl,
  }))
  if (result.sent) {
    logger.info(`[WhatsApp] Receipt link for #${billNumber} sent to ${normPhone} — MessageId: ${result.campaignId}`)
  } else {
    logger.warn(`[WhatsApp] Receipt link send failed for #${billNumber}: ${result.error}`)
  }
  return result
}

// ─────────────────────────────────────────────────────────────────────────────
// sendOnboardingAlert — notifies admin when a new business registers
//
// Template vittam_onboarding: {{business_name}} {{owner_name}} {{owner_phone}}
// {{business_type}}
//
// Never throws — failures are only logged.
// ─────────────────────────────────────────────────────────────────────────────

async function sendOnboardingAlert({ businessName, ownerName, phone, businessType }) {
  // Production only. This alert tells a real person that a real shop signed up,
  // and it fires automatically on every registration — so a dev or staging box
  // pointed at the live API token would page the admin for every test account.
  // Gated on NODE_ENV rather than WHATSAPP_ENABLED because turning that off
  // would also kill OTP, which dev needs to log in at all.
  if (process.env.NODE_ENV !== 'production') {
    logger.info(
      `[WhatsApp] Non-production — onboarding alert for "${businessName}" skipped`)
    return { sent: false, skipped: true }
  }

  if (!ENABLED) {
    logger.info(`[WhatsApp] Disabled — onboarding alert for "${businessName}" skipped`)
    return { sent: false, skipped: true }
  }

  const normAdmin = normalisePhone(ADMIN_PHONE)
  if (!normAdmin) {
    logger.warn('[WhatsApp] WHATSAPP_ADMIN_PHONE not set — skipping onboarding alert')
    return { sent: false, error: 'Admin phone not configured' }
  }

  const result = await metaSend(normAdmin, TEMPLATES.onboarding, namedBody({
    business_name: businessName,
    owner_name:    ownerName,
    owner_phone:   phone,
    business_type: businessType,
  }))
  if (result.sent) {
    logger.info(`[WhatsApp] Onboarding alert sent for "${businessName}" — MessageId: ${result.campaignId}`)
  } else {
    logger.warn(`[WhatsApp] Onboarding alert failed for "${businessName}": ${result.error}`)
  }
  return result
}

// ─────────────────────────────────────────────────────────────────────────────
// sendDemoRequest — notifies admin when someone books a demo on the landing page
//
// Template vittam_demo: {{customer_name}} {{mobile_number}} {{business_type}}
//   {{preferred_date}} {{preferred_time}} {{current_billing_software}}
//
// Same admin-alert shape as sendOnboardingAlert above, including the
// non-production gate: this pages a real person, and the landing page runs
// against the live API from a dev machine.
//
// Never throws — failures are only logged. A booking must still be recorded as
// received even when the provider is down; chasing it is a human problem.
// ─────────────────────────────────────────────────────────────────────────────

async function sendDemoRequest({ name, mobile, businessType, date, time, currentSoftware }) {
  if (process.env.NODE_ENV !== 'production') {
    logger.info(`[WhatsApp] Non-production — demo request from "${name}" skipped`)
    return { sent: false, skipped: true }
  }

  if (!ENABLED) {
    logger.info(`[WhatsApp] Disabled — demo request from "${name}" skipped`)
    return { sent: false, skipped: true }
  }

  const normAdmin = normalisePhone(ADMIN_PHONE)
  if (!normAdmin) {
    logger.warn('[WhatsApp] WHATSAPP_ADMIN_PHONE not set — skipping demo request')
    return { sent: false, error: 'Admin phone not configured' }
  }

  // Typed by the public: waText (in namedBody) strips what Meta would reject.
  const result = await metaSend(normAdmin, TEMPLATES.demo, namedBody({
    customer_name:            name,
    mobile_number:            mobile,
    business_type:            businessType,
    preferred_date:           date,
    preferred_time:           time,
    current_billing_software: currentSoftware,
  }))
  if (result.sent) {
    logger.info(`[WhatsApp] Demo request sent for "${name}" — MessageId: ${result.campaignId}`)
  } else {
    logger.warn(`[WhatsApp] Demo request failed for "${name}": ${result.error}`)
  }
  return result
}

// ─────────────────────────────────────────────────────────────────────────────
// sendCampaignMessage — an owner's offer/announcement to one customer
//
// Template variables: {1} shop_name  {2} message  (a Meta-approved MARKETING
// template, e.g. "Message from {1}: {2}" — set WHATSAPP_TPL_CAMPAIGN).
//
// Never throws — returns { sent, skipped?, error?, campaignId? } so the caller
// can log every recipient.
// ─────────────────────────────────────────────────────────────────────────────

// Sample is comma-separated, so a comma inside the text would shift it into a
// third variable; and Meta rejects newlines/tabs inside a template variable.
// U+201A looks like a comma to a reader and is not one to the parser.
function campaignText(v) {
  return String(v ?? '')
    .replace(/,/g, '‚')
    .replace(/\s*[\r\n\t]+\s*/g, ' · ')
    .replace(/ {4,}/g, '   ')
    .trim()
}

async function sendCampaignMessage({ phone, shopName, message }) {
  const CAMPAIGN_TEMPLATE = process.env.WHATSAPP_TPL_CAMPAIGN || ''
  const normPhone = normalisePhone(phone)
  if (!normPhone) return { sent: false, error: 'Invalid phone number' }

  if (!ENABLED) {
    logger.info(`[WhatsApp] Disabled — campaign message to ${normPhone} skipped`)
    return { sent: false, skipped: true, error: 'WhatsApp sending is disabled' }
  }
  if (!API_TOKEN || API_TOKEN.startsWith('REPLACE')) {
    return { sent: false, skipped: true, error: 'API token not configured' }
  }
  if (!CAMPAIGN_TEMPLATE || CAMPAIGN_TEMPLATE.startsWith('REPLACE')) {
    return { sent: false, skipped: true, error: 'Campaign template not configured' }
  }

  let result
  try {
    result = await postForm('/whatsapp/SendMessage', {
      ApiToken:     API_TOKEN,
      TemplateId:   CAMPAIGN_TEMPLATE,
      QuickNumber:  normPhone,
      Sample:       [campaignText(shopName), campaignText(message)].join(','),
      CampaignName: 'customer_campaign',
    })
  } catch (err) {
    return { sent: false, error: err.message }
  }

  const success = result.IsSuccess === true || result.ErrorCode === 0
  return success
    ? { sent: true, campaignId: result.ReturnData }
    : { sent: false, error: result.ErrorDescription || JSON.stringify(result) }
}

// ─────────────────────────────────────────────────────────────────────────────
// logWhatsappSend — one whatsapp_bill_log row per receipt send (migration 077),
// counted per business on the Vittam admin dashboard.
//
// Never throws: a lost log row must not fail a message that already went out.
// ─────────────────────────────────────────────────────────────────────────────

async function logWhatsappSend({ businessId, billId, settlementId, mode, status, campaignId, error }) {
  try {
    await poolConnect
    await pool.request()
      .input('business_id',   sql.UniqueIdentifier, businessId)
      .input('bill_id',       sql.UniqueIdentifier, billId       || null)
      .input('settlement_id', sql.UniqueIdentifier, settlementId || null)
      .input('mode',          sql.NVarChar(10),     mode)
      .input('status',        sql.NVarChar(10),     status)
      .input('campaign_id',   sql.NVarChar(100),    campaignId ? String(campaignId) : null)
      .input('error_detail',  sql.NVarChar(500),    error ? String(error).slice(0, 500) : null)
      .query(`
        INSERT INTO whatsapp_bill_log
          (business_id, bill_id, settlement_id, mode, status, campaign_id, error_detail)
        VALUES
          (@business_id, @bill_id, @settlement_id, @mode, @status, @campaign_id, @error_detail)
      `)
  } catch (e) {
    logger.warn({ err: e }, '[WhatsApp] send log insert failed')
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// sendReceiptLink — the one api/deeplink decision every "send receipt on
// WhatsApp" endpoint shares (a bill, a credit settlement). Returns the HTTP
// { status, body } for the route to send:
//   'api'      (paid) — sent here via the template; failure is reported, with
//                       NO deeplink fallback (paid tier is API-only).
//   'deeplink' (free) — { mode:'deeplink', phone, message } for the app to
//                       open the cashier's own WhatsApp with.
// ─────────────────────────────────────────────────────────────────────────────

async function sendReceiptLink({ whatsappMode, phone, shopName, billNumber, receiptUrl, message,
                                 businessId, billId, settlementId }) {
  const ref = { businessId, billId, settlementId }
  if (whatsappMode === 'api') {
    const result = await sendBillLink({ phone, shopName, billNumber, receiptUrl })
    await logWhatsappSend({
      ...ref, mode: 'api',
      status: result.sent ? 'sent' : result.skipped ? 'skipped' : 'failed',
      campaignId: result.campaignId, error: result.error,
    })
    if (result.sent) {
      return { status: 200, body: { mode: 'api', sent: true, campaign_id: result.campaignId } }
    }
    if (result.skipped) {
      return { status: 503, body: { mode: 'api', sent: false, error: 'WhatsApp API sending is disabled' } }
    }
    return {
      status: 502,
      body: { mode: 'api', sent: false, error: result.error || 'Failed to send WhatsApp message' },
    }
  }
  await logWhatsappSend({ ...ref, mode: 'deeplink', status: 'opened' })
  return {
    status: 200,
    body: { mode: 'deeplink', phone: normalisePhone(phone), message, receipt_url: receiptUrl },
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// sendPointsMessage — "you earned N points, balance M" after a paid bill.
//
// A Utility template (set WHATSAPP_TPL_POINTS), e.g.
//   "Thank you for visiting {1}. You earned {2} points. Your balance is {3} points."
// Never throws — returns { sent, skipped?, error?, campaignId? }.
// ─────────────────────────────────────────────────────────────────────────────
async function sendPointsMessage({ phone, shopName, earned, balance }) {
  const TEMPLATE = process.env.WHATSAPP_TPL_POINTS || ''
  const normPhone = normalisePhone(phone)
  if (!normPhone) return { sent: false, error: 'Invalid phone number' }
  if (!ENABLED) return { sent: false, skipped: true, error: 'WhatsApp sending is disabled' }
  if (!API_TOKEN || API_TOKEN.startsWith('REPLACE')) {
    return { sent: false, skipped: true, error: 'API token not configured' }
  }
  if (!TEMPLATE || TEMPLATE.startsWith('REPLACE')) {
    return { sent: false, skipped: true, error: 'Points template not configured' }
  }
  let result
  try {
    result = await postForm('/whatsapp/SendMessage', {
      ApiToken:     API_TOKEN,
      TemplateId:   TEMPLATE,
      QuickNumber:  normPhone,
      Sample:       [campaignText(shopName), String(earned), String(balance)].join(','),
      CampaignName: 'points_earned',
    })
  } catch (err) {
    return { sent: false, error: err.message }
  }
  const success = result.IsSuccess === true || result.ErrorCode === 0
  return success
    ? { sent: true, campaignId: result.ReturnData }
    : { sent: false, error: result.ErrorDescription || JSON.stringify(result) }
}

module.exports = { sendPointsMessage, sendOtp, verifyOtp, normalisePhone, sendBillLink, sendReceiptLink, logWhatsappSend, sendOnboardingAlert, sendDemoRequest, sendCampaignMessage, campaignText }
