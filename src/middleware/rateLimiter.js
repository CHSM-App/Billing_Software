const { rateLimit, ipKeyGenerator } = require('express-rate-limit');
const { verifyAccessToken } = require('../auth');

// Shared handler — adds Retry-After and a consistent JSON body.
//
// NOTE: express-rate-limit v7+ passes the handler as (req, res, next, options).
// The previous 3-arg signature bound `options` to `next`, so options.windowMs
// and options.message were undefined — producing a 429 body of
// {"retry_after_seconds": null} with NO `error` field. Clients then showed a
// generic "Something went wrong" because there was no message to display.
function onLimitReached(req, res, next, options) {
  // Prefer the actual reset time set on the request; fall back to windowMs.
  const resetMs = req.rateLimit && req.rateLimit.resetTime
    ? req.rateLimit.resetTime.getTime() - Date.now()
    : options.windowMs;
  const retryAfterSec = Math.max(1, Math.ceil(resetMs / 1000));
  res.set('Retry-After', String(retryAfterSec));
  res.status(options.statusCode || 429).json({
    error: options.message,
    retry_after_seconds: retryAfterSec,
  });
}

// Returns the user_id from a valid access token, or null when the request is
// anonymous / the token is expired or forged.
//
// Memoised on the request: express-rate-limit calls keyGenerator AND max for
// every request, and requireAuth verifies again downstream — three HMAC checks
// of the same token otherwise.
function tokenUserId(req) {
  if (req._rlUserId !== undefined) return req._rlUserId;
  const header = req.headers['authorization'];
  let userId = null;
  if (header && header.startsWith('Bearer ')) {
    try {
      userId = verifyAccessToken(header.slice(7)).user_id;
    } catch (_) {
      userId = null;
    }
  }
  req._rlUserId = userId;
  return userId;
}

// Global limiter. Deliberately NOT a throttle on normal app use.
//
// Rate limiting belongs on the endpoints that cost something or are attack
// surfaces — login, registration, WhatsApp sends. Billing is not one of them:
// a till mid-service that gets a 429 cannot settle the customer in front of it,
// which is a far worse outcome than whatever the limit was guarding against.
// Two earlier versions of this got that wrong: an IP-only key meant every till
// in a shop shared one budget, so the busier the shop the sooner the whole
// floor locked up at once.
//
// So: signed-in requests are keyed per user with a ceiling set far above any
// human workflow (~55/sec sustained). It exists only to stop a runaway retry
// loop or a stolen token hammering the database — a real cashier will never
// come near it. Anonymous traffic (login page, QR ordering, receipts, landing
// page) keeps a normal per-IP budget, since that is the part strangers can
// reach.
const AUTHED_MAX = 50000;   // per user per 15 min — a backstop, not a throttle
const ANON_MAX   = 1000;    // per IP per 15 min — shared by a shop's guests

function globalKey(req) {
  const userId = tokenUserId(req);
  if (userId) return `u:${userId}`;
  // ipKeyGenerator normalises IPv6 to a /56 subnet, so a client holding a whole
  // IPv6 range can't sidestep the limit by rotating addresses.
  return `ip:${ipKeyGenerator(req.ip)}`;
}

function globalMax(req) {
  return tokenUserId(req) ? AUTHED_MAX : ANON_MAX;
}

const globalLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: globalMax,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: globalKey,
  message: 'Too many requests. Please slow down.',
  handler: onLimitReached,
});

// GET /health + /api/health — 600 per IP per minute.
//
// Health sits AHEAD of globalLimiter (see server.js) so a shop that exhausts
// its app budget can still find out it is online — sharing one bucket let the
// app rate-limit itself into a permanent offline state. Ahead of it, though, is
// not the same as unlimited: this endpoint is unauthenticated and runs a
// `SELECT 1`, so without a ceiling anyone could hammer the database through it.
// Its own generous per-IP bucket gives it both properties. 600/min is ~10/sec,
// far above real clients (each device probes at most once per 3s, and only
// while offline), so it never fires in normal use.
const healthLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 600,
  standardHeaders: true,
  legacyHeaders: false,
  message: 'Too many requests. Please slow down.',
  handler: onLimitReached,
});

// POST /api/bills/send-whatsapp + /bills/:id/whatsapp — 300 per user per hour.
//
// These actually send a WhatsApp message, so they cost money and burn provider
// quota; unlike billing, they DO deserve a limit. 300/hour is ~5 a minute
// sustained, well above a busy shop messaging a receipt to every customer, so
// it only catches a runaway loop or a stolen token.
const whatsappLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 300,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: globalKey,
  message: 'Too many WhatsApp messages. Please try again later.',
  handler: onLimitReached,
});

// POST /api/vendor-bills/scan — 30 per user per hour, failures INCLUDED.
//
// Each scan is a paid AI call. The monthly allowance (subscriptions.
// purchase_scan_limit) is the commercial control, but it only counts
// SUCCESSFUL scans — this caps retries of unreadable photos and runaway loops.
// 30/hour is far above an owner entering a stack of supplier bills.
const purchaseScanLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 30,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: globalKey,
  message: 'Too many bill scans. Please try again in a little while.',
  handler: onLimitReached,
});

// POST /api/login — 20 failed attempts per (IP + phone) per 15 minutes.
//
// Keyed on IP *and* the phone being logged in, not IP alone. On shared/NAT'd
// networks (one shop's staff behind a single public IP, or CGNAT) an IP-only
// key means coworkers share one budget and lock each other out. Combining the
// phone isolates each account's attempts so one user's typos never block
// others on the same network. Per-account lockout (users.locked_until) still
// provides the tighter, credential-stuffing-resistant guard.
const loginLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 20,
  standardHeaders: true,  // RateLimit-* headers (RFC 6585)
  legacyHeaders: false,
  // ipKeyGenerator, not raw req.ip: an IPv6 client owns a whole subnet and
  // could otherwise rotate addresses to reset its login budget at will.
  keyGenerator: (req) =>
    `${ipKeyGenerator(req.ip)}:${req.body && req.body.phone ? req.body.phone : ''}`,
  message: 'Too many login attempts. Please try again in 15 minutes.',
  handler: onLimitReached,
  skipSuccessfulRequests: true, // only count failures toward the limit
});

// POST /api/login — 30 failed attempts per IP per hour, across ALL phones.
//
// loginLimiter above is keyed on IP + phone, so every new phone handed one
// attacker a fresh budget: try the ten commonest PINs on each of a thousand
// numbers. This caps the spray itself. A shop's staff behind one NAT mistyping
// their PIN never get near 30 failures an hour; successes are not counted.
const loginIpFailLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 30,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: (req) => ipKeyGenerator(req.ip),
  message: 'Too many failed logins from this network. Please try again in an hour.',
  handler: onLimitReached,
  skipSuccessfulRequests: true,
});

// POST /api/register — 10 registrations per IP per hour
const registerLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 10,
  standardHeaders: true,
  legacyHeaders: false,
  message: 'Too many registration attempts. Please try again in 1 hour.',
  handler: onLimitReached,
  skipSuccessfulRequests: true,
});

// POST /api/register — 5 accounts per IP per day, successes INCLUDED.
//
// registerLimiter above only counts failures, so one IP could create unlimited
// free trials — each a fresh WhatsApp sender. A real shop signs up once; five
// leaves room for a reseller onboarding a few shops from one office.
const registerAccountLimiter = rateLimit({
  windowMs: 24 * 60 * 60 * 1000,
  max: 5,
  standardHeaders: true,
  legacyHeaders: false,
  message: 'Too many accounts created from this network today. Please try again tomorrow.',
  handler: onLimitReached,
});

// POST /api/refresh — 60 requests per IP per 15 minutes.
// skipSuccessfulRequests: true means only failed/rejected refreshes count,
// so normal token rotation by a legitimate client never hits this limit.
const refreshLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 60,
  standardHeaders: true,
  legacyHeaders: false,
  message: 'Too many token refresh requests. Please try again in 15 minutes.',
  handler: onLimitReached,
  skipSuccessfulRequests: true,
});

// POST /api/account/deletion/request + /confirm + /cancel
// 15 attempts per IP per hour — bounded because each attempt triggers a WhatsApp OTP
const deletionLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 15,
  standardHeaders: true,
  legacyHeaders: false,
  message: 'Too many account deletion attempts. Please try again in 1 hour.',
  handler: onLimitReached,
  skipSuccessfulRequests: false,
});

// The public customer pages (/store/:token, /order/:qrToken) — 30 per IP per
// minute. A brisk ceiling so a shared shop link cannot be used to hammer the
// endpoints, while staying far above a customer browsing a menu.
//
// Declared here rather than inline in the routes so it can be swapped out the
// same way as every other limiter: as a route-local const it was invisible to
// the test stub, and a suite exercising a storefront tripped its own limit
// partway through with a 429 that looked like a product bug.
const publicPageLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 30,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'Too many requests. Please slow down.' },
  handler: onLimitReached,
});

// POST /admin/api/login — 5 failed attempts per IP per 15 minutes.
//
// The admin password unlocks every business on the platform, and it is the
// only factor. The global limiter's 1000/15min allowed ~100k guesses a day.
const adminLoginLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 5,
  standardHeaders: true,
  legacyHeaders: false,
  message: 'Too many login attempts. Please try again in 15 minutes.',
  handler: onLimitReached,
  skipSuccessfulRequests: true,
});

// GET /receipt/:token/pdf — 5 per IP per minute. Each one starts a headless
// browser, so it gets a far tighter budget than an ordinary public page. A
// customer downloads their receipt once or twice.
const pdfLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 5,
  standardHeaders: true,
  legacyHeaders: false,
  message: 'Too many PDF downloads. Please wait a minute.',
  handler: onLimitReached,
});

// ─── OTP limiters, keyed on the PHONE rather than the IP ────────────────────
//
// An OTP is per-phone, so the only key that actually bounds an attack on one is
// the phone. IP keying does not: a 6-digit code live for 10 minutes gives 300
// guesses per IP per window at the old 30/min storefront limit, and cheap
// proxies turn that into as many attempts as the attacker cares to pay for.
// Unlike staff login there is no per-account lockout behind these (no row to
// lock — verifyOtp matches a hash), so these limiters ARE the control.
//
// Keyed on phone + IP: phone alone would let one attacker lock a victim out of
// their own OTP by burning the budget from anywhere.
function phoneKey(req) {
  const digits = String(req.body?.phone ?? '').replace(/\D/g, '').slice(-10);
  // No phone in the body → fall back to IP alone, so a malformed flood is still
  // bounded. ipKeyGenerator normalises IPv6 into a sensible subnet bucket.
  return digits ? `${digits}:${ipKeyGenerator(req.ip)}` : ipKeyGenerator(req.ip);
}

// Verifying an OTP — 8 attempts per phone per 15 minutes. A real customer needs
// one or two; 8 leaves room for typos while making a 1-in-1,000,000 code
// unguessable in the 10 minutes it stays valid.
const otpVerifyLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 8,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: phoneKey,
  message: { error: 'Too many incorrect codes. Please request a new one shortly.' },
  handler: onLimitReached,
});

// Requesting an OTP — 5 per phone per 15 minutes. Each one sends a real
// WhatsApp message that costs money and lands on someone's phone, so this is
// as much an anti-harassment control as an anti-abuse one: without it the
// endpoint is a way to bomb an arbitrary number at somebody else's expense.
const otpSendLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 5,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: phoneKey,
  message: { error: 'Too many code requests. Please wait a few minutes.' },
  handler: onLimitReached,
});

// Requesting an OTP — 10 per phone per DAY, whatever the IP.
//
// otpSendLimiter is phone + IP so an attacker cannot lock a victim out, but
// that also lets anyone with many IPs flood one number with codes. This is the
// ceiling on the flood: no real person needs more than ten codes in a day
// across register, forgot-PIN, deletion, the store and table ordering.
// ponytail: in-memory store — exact for the single iisnode process; a restart
// resets the count. Move to a shared store if the process count is raised.
function phoneOnlyKey(req) {
  const digits = String(req.body?.phone ?? '').replace(/\D/g, '').slice(-10);
  return digits ? `otp-phone:${digits}` : `otp-ip:${ipKeyGenerator(req.ip)}`;
}
const otpPhoneDailyLimiter = rateLimit({
  windowMs: 24 * 60 * 60 * 1000,
  max: 10,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: phoneOnlyKey,
  message: { error: 'Too many codes sent to this number today. Please try again tomorrow.' },
  handler: onLimitReached,
});

// POST /api/demo/request — 10 per IP per hour.
//
// Public and unauthenticated, and each accepted request sends a WhatsApp
// template to the admin's phone. Ten is far above a genuine visitor booking a
// demo (who submits once) and low enough that the form cannot be turned into a
// way to spam that phone.
const demoLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 10,
  standardHeaders: true,
  legacyHeaders: false,
  message: 'Too many demo requests. Please try again in 1 hour.',
  handler: onLimitReached,
});

// /internal/billing/* — the server-to-server surface the Invoice & Subscription
// Portal uses to read Vittam's own paying customers (see routes/billingIntegration.js).
// The bearer key is a long random secret, so no legitimate caller should ever
// fail this check — which makes any failure worth throttling hard, same
// reasoning as adminLoginLimiter. Counts only rejected (401) requests, so the
// portal's normal traffic never spends this budget.
const billingIntegrationLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 10,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: (req) => ipKeyGenerator(req.ip),
  message: 'Too many requests. Please try again later.',
  handler: onLimitReached,
  skipSuccessfulRequests: true,
});

// Caption generation costs an AI call; 20/hour is plenty for an owner drafting posts.
const captionLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 20,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: globalKey,
  message: 'Too many caption requests. Please try again in a little while.',
  handler: onLimitReached,
});

module.exports = { captionLimiter, globalLimiter, globalKey, globalMax, healthLimiter, whatsappLimiter, purchaseScanLimiter, loginLimiter, loginIpFailLimiter, otpPhoneDailyLimiter, registerLimiter, registerAccountLimiter, refreshLimiter, deletionLimiter, demoLimiter, otpSendLimiter, otpVerifyLimiter, publicPageLimiter, pdfLimiter, adminLoginLimiter, billingIntegrationLimiter };
