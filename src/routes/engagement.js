// =============================================================================
// /api/engagement — the owner's automatic messages (birthday, anniversary,
// miss-you, yearly invite): settings + wording, what was sent, run now.
// /internal/engagement/run — the daily trigger (one call from any scheduler).
// The rules live in src/engagement.js.
// =============================================================================

const express = require('express');
const crypto = require('crypto');
const { pool, poolConnect, sql } = require('../db');
const { requireAuth } = require('../auth');
const { whatsappLimiter, captionLimiter } = require('../middleware/rateLimiter');
const caption = require('../caption');
const logger = require('../logger');
const { customersAllowed, billPhoneMatch } = require('../customers');
const engagement = require('../engagement');

const api = express.Router();

api.use(requireAuth, async (req, res, next) => {
  if (req.user.role !== 'owner') return res.status(403).json({ error: 'Owner access required' });
  try {
    if (await customersAllowed(req.user.business_id)) return next();
    return res.status(403).json({ error: 'customers_disabled' });
  } catch (err) {
    logger.error({ err }, 'engagement entitlement check failed');
    return res.status(500).json({ error: 'Failed to load automations' });
  }
});

const FLAGS = ['birthday_on', 'anniversary_on', 'miss_you_on', 'yearly_on', 'new_dish_on', 'regular_on', 'points_msg_on'];
const NUMBERS = {
  birthday_days_before: [1, 30], miss_you_fallback_days: [14, 365],
  yearly_days_before: [1, 60], max_per_30d: [1, 30],
  birthday_bonus: [0, 5000], anniversary_bonus: [0, 5000],
  regular_bonus: [0, 5000], regular_min_visits: [2, 30],
  birthday_offer: [0, 100000], anniversary_offer: [0, 100000], regular_offer: [0, 100000],
  offer_valid_days: [1, 60], offer_max: [0, 100000],
};
const MAX_TEMPLATE = 400;

// GET /api/engagement/settings → { ...flags, ...numbers, templates, defaults }
api.get('/settings', async (req, res) => {
  try {
    await poolConnect;
    const s = await engagement.getSettings(req.user.business_id);
    return res.json({ ...s, defaults: engagement.defaultsFor(s.business_type), recommended: engagement.recommendedFor(s.business_type) });
  } catch (err) {
    logger.error({ err }, 'engagement settings error');
    return res.status(500).json({ error: 'Failed to load automations' });
  }
});

// PUT /api/engagement/settings — any subset; templates.{kind} '' = back to default.
api.put('/settings', async (req, res) => {
  const body = req.body || {};
  const next = {};
  for (const [k, [min, max]] of Object.entries(NUMBERS)) {
    if (body[k] === undefined) continue;
    const n = Number(body[k]);
    if (!Number.isInteger(n) || n < min || n > max) {
      return res.status(400).json({ error: `${k} must be a whole number from ${min} to ${max}` });
    }
    next[k] = n;
  }
  for (const k of FLAGS) if (body[k] !== undefined) next[k] = !!body[k];
  if (body.offer_type !== undefined) {
    if (!['percent', 'flat'].includes(body.offer_type)) return res.status(400).json({ error: 'offer_type must be percent or flat' });
    next.offer_type = body.offer_type;
  }
  const templates = body.templates && typeof body.templates === 'object' ? body.templates : {};
  for (const [kind, text] of Object.entries(templates)) {
    if (!engagement.KINDS.includes(kind) || typeof text !== 'string' || text.trim().length > MAX_TEMPLATE) {
      return res.status(400).json({ error: `templates.${kind} must be text up to ${MAX_TEMPLATE} characters` });
    }
  }
  try {
    await poolConnect;
    const m = { ...(await engagement.getSettings(req.user.business_id)), ...next };
    if (m.offer_type === 'percent' && Math.max(m.birthday_offer, m.anniversary_offer, m.regular_offer) > 100) {
      return res.status(400).json({ error: 'A percent offer cannot be more than 100' });
    }
    await pool.request()
      .input('b', sql.UniqueIdentifier, req.user.business_id)
      .input('birthday_on', sql.Bit, m.birthday_on ? 1 : 0)
      .input('anniversary_on', sql.Bit, m.anniversary_on ? 1 : 0)
      .input('miss_you_on', sql.Bit, m.miss_you_on ? 1 : 0)
      .input('yearly_on', sql.Bit, m.yearly_on ? 1 : 0)
      .input('new_dish_on', sql.Bit, m.new_dish_on ? 1 : 0)
      .input('bd', sql.Int, m.birthday_days_before)
      .input('mf', sql.Int, m.miss_you_fallback_days)
      .input('yd', sql.Int, m.yearly_days_before)
      .input('mx', sql.Int, m.max_per_30d)
      .input('regular_on', sql.Bit, m.regular_on ? 1 : 0)
      .input('pm', sql.Bit, m.points_msg_on ? 1 : 0)
      .input('rb', sql.Int, m.regular_bonus)
      .input('rv', sql.Int, m.regular_min_visits)
      .input('bb', sql.Int, m.birthday_bonus)
      .input('ab', sql.Int, m.anniversary_bonus)
      .input('ot', sql.NVarChar(10), m.offer_type)
      .input('ovd', sql.Int, m.offer_valid_days)
      .input('omx', sql.Int, m.offer_max)
      .input('bo', sql.Int, m.birthday_offer)
      .input('ao', sql.Int, m.anniversary_offer)
      .input('ro', sql.Int, m.regular_offer)
      .query(`
        MERGE engagement_settings WITH (HOLDLOCK) AS t
        USING (SELECT @b AS business_id) AS s ON t.business_id = s.business_id
        WHEN NOT MATCHED THEN
          INSERT (business_id, birthday_on, anniversary_on, miss_you_on, yearly_on, new_dish_on,
                  birthday_days_before, miss_you_fallback_days, yearly_days_before, max_per_30d,
                  birthday_bonus, anniversary_bonus, regular_on, points_msg_on, regular_bonus, regular_min_visits,
                  offer_type, offer_valid_days, offer_max, birthday_offer, anniversary_offer, regular_offer)
          VALUES (@b, @birthday_on, @anniversary_on, @miss_you_on, @yearly_on, @new_dish_on, @bd, @mf, @yd, @mx, @bb, @ab, @regular_on, @pm, @rb, @rv, @ot, @ovd, @omx, @bo, @ao, @ro)
        WHEN MATCHED THEN UPDATE SET
          birthday_on = @birthday_on, anniversary_on = @anniversary_on, miss_you_on = @miss_you_on,
          yearly_on = @yearly_on, new_dish_on = @new_dish_on, birthday_days_before = @bd, miss_you_fallback_days = @mf,
          yearly_days_before = @yd, max_per_30d = @mx, birthday_bonus = @bb, anniversary_bonus = @ab, regular_on = @regular_on, points_msg_on = @pm, regular_bonus = @rb, regular_min_visits = @rv,
          offer_type = @ot, offer_valid_days = @ovd, offer_max = @omx, birthday_offer = @bo,
          anniversary_offer = @ao, regular_offer = @ro, updated_at = GETUTCDATE();`);
    for (const [kind, text] of Object.entries(templates)) {
      const t = text.trim();
      const r = pool.request().input('b', sql.UniqueIdentifier, req.user.business_id)
        .input('kind', sql.NVarChar(30), kind);
      if (!t) {
        await r.query('DELETE FROM engagement_templates WHERE business_id = @b AND kind = @kind');
      } else {
        await r.input('body', sql.NVarChar(500), t).query(`
          MERGE engagement_templates WITH (HOLDLOCK) AS t
          USING (SELECT @b AS business_id, @kind AS kind) AS s
            ON t.business_id = s.business_id AND t.kind = s.kind
          WHEN MATCHED THEN UPDATE SET body = @body
          WHEN NOT MATCHED THEN INSERT (business_id, kind, body) VALUES (@b, @kind, @body);`);
      }
    }
    const saved = await engagement.getSettings(req.user.business_id);
    return res.json({ ...saved, defaults: engagement.defaultsFor(saved.business_type), recommended: engagement.recommendedFor(saved.business_type) });
  } catch (err) {
    logger.error({ err }, 'engagement settings save error');
    return res.status(500).json({ error: 'Failed to save automations' });
  }
});

// GET /api/engagement/preview?kind=birthday[&customer_id=] — the message as it
// would be sent, without sending. Without a customer, a sample name is used.
api.get('/preview', async (req, res) => {
  const kind = String(req.query.kind || '');
  if (!engagement.KINDS.includes(kind)) return res.status(400).json({ error: 'Unknown kind' });
  try {
    await poolConnect;
    const b = req.user.business_id;
    const s = await engagement.getSettings(b);
    let c = { name: 'Asha Patil', points: 120 };
    if (req.query.customer_id) {
      const r = await pool.request().input('b', sql.UniqueIdentifier, b)
        .input('id', sql.UniqueIdentifier, req.query.customer_id).query(
          `SELECT name, (SELECT ISNULL(SUM(points), 0) FROM loyalty_ledger WHERE customer_id = customers.id) AS points
           FROM customers WHERE id = @id AND business_id = @b`);
      if (!r.recordset[0]) return res.status(404).json({ error: 'Customer not found' });
      c = r.recordset[0];
    }
    const shop = (await pool.request().input('b', sql.UniqueIdentifier, b)
      .query('SELECT name FROM businesses WHERE id = @b')).recordset[0]?.name || '';
    return res.json({ message: engagement.render(s.templates[kind], {
      name: (c.name || '').trim().split(/\s+/)[0] || 'there', shop, points: c.points }) });
  } catch (err) {
    logger.error({ err }, 'engagement preview error');
    return res.status(500).json({ error: 'Failed to preview' });
  }
});

// GET /api/engagement/activity — the last 50 automatic messages.
api.get('/activity', async (req, res) => {
  try {
    await poolConnect;
    const r = await pool.request().input('b', sql.UniqueIdentifier, req.user.business_id).query(`
      SELECT TOP 50 m.kind, m.status, m.created_at, c.name, m.phone
      FROM campaign_messages m LEFT JOIN customers c ON c.id = m.customer_id
      WHERE m.business_id = @b AND m.kind IS NOT NULL ORDER BY m.created_at DESC`);
    return res.json({ items: r.recordset });
  } catch (err) {
    logger.error({ err }, 'engagement activity error');
    return res.status(500).json({ error: 'Failed to load activity' });
  }
});

// POST /api/engagement/run — send what is due for this business now. Safe to
// repeat: each customer gets each message once.
api.post('/run', whatsappLimiter, async (req, res) => {
  try {
    return res.json(await engagement.runBusiness(req.user.business_id));
  } catch (err) {
    logger.error({ err }, 'engagement run error');
    return res.status(500).json({ error: 'Failed to run automations' });
  }
});

// POST /api/engagement/caption { idea, language } → { captions: [3 texts] }
// Text only: nothing is sent to anyone.
api.post('/caption', captionLimiter, async (req, res) => {
  const idea = String(req.body?.idea || '').trim();
  const language = String(req.body?.language || 'en');
  if (idea.length < 3 || idea.length > 300) {
    return res.status(400).json({ error: 'Describe the offer in 3 to 300 characters' });
  }
  if (!caption.LANGUAGES[language]) return res.status(400).json({ error: 'Unknown language' });
  if (!caption.isConfigured()) return res.status(503).json({ error: 'Caption writing is not set up' });
  try {
    await poolConnect;
    const b = (await pool.request().input('b', sql.UniqueIdentifier, req.user.business_id)
      .query('SELECT name, business_type FROM businesses WHERE id = @b')).recordset[0] || {};
    const captions = await caption.generateCaptions({
      idea, language, shopName: b.name || '', businessType: b.business_type || 'shop' });
    return res.json({ captions });
  } catch (err) {
    logger.error({ err }, 'caption generation error');
    return res.status(502).json({ error: 'Could not write captions right now. Try again.' });
  }
});

// GET /api/engagement/audience?group=all|regular|lapsed → { count }
// How many customers a campaign for that group would reach. Counts only; nothing is sent.
//   all     = messageable customers with a finalized bill
//   regular = 3+ finalized bills in the last 90 days
//   lapsed  = had a bill, but none in the last 60 days
const AUDIENCE = {
  all: '',
  regular: `AND (SELECT COUNT(*) FROM bills b WHERE b.business_id = c.business_id AND ${billPhoneMatch('c.phone')}
            AND b.status = 'finalized' AND b.created_at >= DATEADD(day, -90, GETUTCDATE())) >= 3`,
  lapsed: `AND NOT EXISTS (SELECT 1 FROM bills b WHERE b.business_id = c.business_id AND ${billPhoneMatch('c.phone')}
            AND b.status = 'finalized' AND b.created_at >= DATEADD(day, -60, GETUTCDATE()))`,
};
const isGroup = (g) => Object.prototype.hasOwnProperty.call(AUDIENCE, g);
async function audienceCount(businessId, group) {
  await poolConnect;
  const r = await pool.request().input('b', sql.UniqueIdentifier, businessId).query(`
      SELECT COUNT(*) AS n FROM customers c
      WHERE c.business_id = @b AND c.opted_out = 0
        AND EXISTS (SELECT 1 FROM bills b WHERE b.business_id = c.business_id AND ${billPhoneMatch('c.phone')}
                    AND b.status = 'finalized')
        ${AUDIENCE[group]}`);
  return r.recordset[0].n;
}
api.get('/audience', async (req, res) => {
  const group = String(req.query.group || 'all');
  if (!isGroup(group)) return res.status(400).json({ error: 'Unknown group' });
  try {
    return res.json({ count: await audienceCount(req.user.business_id, group) });
  } catch (err) {
    logger.error({ err }, 'audience count error');
    return res.status(500).json({ error: 'Failed to count customers' });
  }
});

// ── Campaigns (drafts) ───────────────────────────────────────────────────────
// The owner writes a message and picks who it is for; it is SAVED as a draft.
// Nothing here sends anything — sending is a later step.
// POST /campaigns { name, message, audience }   GET /campaigns   DELETE /campaigns/:id
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
// Shared by create and edit: the cleaned fields, or { error }.
function readCampaign(body) {
  const name = String(body?.name || '').trim();
  const message = String(body?.message || '').trim();
  const audience = String(body?.audience || '');
  if (name.length < 1 || name.length > 100) return { error: 'name must be 1 to 100 characters' };
  if (message.length < 1 || message.length > 500) return { error: 'message must be 1 to 500 characters' };
  if (!isGroup(audience)) return { error: 'Unknown audience' };
  return { name, message, audience };
}

api.post('/campaigns', async (req, res) => {
  const { name, message, audience, error } = readCampaign(req.body);
  if (error) return res.status(400).json({ error });
  try {
    await poolConnect;
    const r = await pool.request()
      .input('b', sql.UniqueIdentifier, req.user.business_id)
      .input('name', sql.NVarChar(100), name).input('message', sql.NVarChar(500), message)
      .input('audience', sql.NVarChar(20), audience)
      .query(`INSERT INTO campaigns (business_id, name, message, audience)
              OUTPUT INSERTED.id, INSERTED.name, INSERTED.message, INSERTED.audience, INSERTED.status, INSERTED.created_at
              VALUES (@b, @name, @message, @audience)`);
    return res.status(201).json(r.recordset[0]);
  } catch (err) {
    logger.error({ err }, 'campaign create error');
    return res.status(500).json({ error: 'Failed to save campaign' });
  }
});

api.get('/campaigns', async (req, res) => {
  try {
    await poolConnect;
    const r = await pool.request().input('b', sql.UniqueIdentifier, req.user.business_id)
      .query(`SELECT TOP 50 id, name, message, audience, status, created_at FROM campaigns
              WHERE business_id = @b ORDER BY created_at DESC`);
    // Counts are per audience group, not per campaign: at most 3 small queries.
    const counts = {};
    for (const g of new Set(r.recordset.map((c) => c.audience))) {
      if (isGroup(g)) counts[g] = await audienceCount(req.user.business_id, g);
    }
    // The shop name is what the customer sees ("Message from <shop>: ...") — used by the preview.
    const shop = (await pool.request().input('b', sql.UniqueIdentifier, req.user.business_id)
      .query('SELECT name FROM businesses WHERE id = @b')).recordset[0]?.name || '';
    return res.json({ shop, items: r.recordset.map((c) => ({ ...c, count: counts[c.audience] ?? 0 })) });
  } catch (err) {
    logger.error({ err }, 'campaign list error');
    return res.status(500).json({ error: 'Failed to load campaigns' });
  }
});

// Only a draft can be edited.
api.put('/campaigns/:id', async (req, res) => {
  if (!UUID_RE.test(req.params.id)) return res.status(404).json({ error: 'Campaign not found' });
  const { name, message, audience, error } = readCampaign(req.body);
  if (error) return res.status(400).json({ error });
  try {
    await poolConnect;
    const r = await pool.request()
      .input('id', sql.UniqueIdentifier, req.params.id).input('b', sql.UniqueIdentifier, req.user.business_id)
      .input('name', sql.NVarChar(100), name).input('message', sql.NVarChar(500), message)
      .input('audience', sql.NVarChar(20), audience)
      .query(`UPDATE campaigns SET name = @name, message = @message, audience = @audience
              WHERE id = @id AND business_id = @b AND status = 'draft'`);
    return r.rowsAffected[0] ? res.json({ ok: true }) : res.status(404).json({ error: 'Campaign not found' });
  } catch (err) {
    logger.error({ err }, 'campaign update error');
    return res.status(500).json({ error: 'Failed to save campaign' });
  }
});

api.delete('/campaigns/:id', async (req, res) => {
  if (!UUID_RE.test(req.params.id)) return res.status(404).json({ error: 'Campaign not found' });
  try {
    await poolConnect;
    const r = await pool.request()
      .input('id', sql.UniqueIdentifier, req.params.id).input('b', sql.UniqueIdentifier, req.user.business_id)
      .query("DELETE FROM campaigns WHERE id = @id AND business_id = @b AND status = 'draft'");
    return r.rowsAffected[0] ? res.json({ ok: true }) : res.status(404).json({ error: 'Campaign not found' });
  } catch (err) {
    logger.error({ err }, 'campaign delete error');
    return res.status(500).json({ error: 'Failed to delete campaign' });
  }
});

// ── Daily trigger ────────────────────────────────────────────────────────────
// Own bearer key (ENGAGEMENT_RUN_KEY), like /internal/billing: rotating it
// affects no login. Unset = the endpoint is off.
const internal = express.Router();
const digest = (v) => crypto.createHash('sha256').update(String(v)).digest();

internal.post('/run', async (req, res) => {
  const key = process.env.ENGAGEMENT_RUN_KEY;
  const token = (req.get('authorization') || '').replace(/^Bearer\s+/i, '');
  if (!key || !crypto.timingSafeEqual(digest(token), digest(key))) {
    return res.status(401).json({ error: 'Unauthorized' });
  }
  try {
    return res.json(await engagement.runAll());
  } catch (err) {
    logger.error({ err }, 'engagement daily run error');
    return res.status(500).json({ error: 'Run failed' });
  }
});

module.exports = api;
module.exports.internal = internal;
