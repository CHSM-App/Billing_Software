// =============================================================================
// /api/loyalty — points settings, a customer's balance + ledger, manual
// adjustments. Money rules live in src/loyalty.js.
// =============================================================================

const express = require('express');
const { pool, poolConnect, sql } = require('../db');
const { requireAuth } = require('../auth');
const logger = require('../logger');
const { canonicalPhone, customersAllowed } = require('../customers');
const loyalty = require('../loyalty');

const router = express.Router();
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function ownerOnly(req, res, next) {
  if (req.user.role !== 'owner') return res.status(403).json({ error: 'Owner access required' });
  return next();
}

// Same per-business switch as Customers (migration 048).
async function allowed(req, res, next) {
  try {
    if (await customersAllowed(req.user.business_id)) return next();
    return res.status(403).json({ error: 'customers_disabled' });
  } catch (err) {
    logger.error({ err }, 'loyalty entitlement check failed');
    return res.status(500).json({ error: 'Failed to load loyalty' });
  }
}

router.use(requireAuth, allowed);

// GET /api/loyalty/settings — any signed-in user (the billing screen needs it).
router.get('/settings', async (req, res) => {
  try {
    return res.json(await loyalty.getSettings(req.user.business_id));
  } catch (err) {
    logger.error({ err }, 'loyalty settings error');
    return res.status(500).json({ error: 'Failed to load loyalty settings' });
  }
});

// PUT /api/loyalty/settings
const SETTING_RULES = {
  earn_points:       { min: 1, max: 100000, int: true },
  earn_per_amount:   { min: 1, max: 10000000 },
  point_value:       { min: 0.01, max: 100000 },
  min_redeem_points: { min: 0, max: 1000000, int: true },
  max_redeem_pct:    { min: 1, max: 100 },
};
router.put('/settings', ownerOnly, async (req, res) => {
  const body = req.body || {};
  const next = {};
  for (const [key, rule] of Object.entries(SETTING_RULES)) {
    if (body[key] === undefined) continue;
    const n = Number(body[key]);
    if (!Number.isFinite(n) || n < rule.min || n > rule.max || (rule.int && !Number.isInteger(n))) {
      return res.status(400).json({ error: `${key} must be between ${rule.min} and ${rule.max}` });
    }
    next[key] = n;
  }
  if (body.enabled !== undefined) next.enabled = !!body.enabled;
  try {
    await poolConnect;
    const cur = await loyalty.getSettings(req.user.business_id);
    const m = { ...cur, ...next };
    await pool.request()
      .input('business_id', sql.UniqueIdentifier, req.user.business_id)
      .input('enabled', sql.Bit, m.enabled ? 1 : 0)
      .input('earn_points', sql.Int, m.earn_points)
      .input('earn_per_amount', sql.Decimal(10, 2), m.earn_per_amount)
      .input('point_value', sql.Decimal(10, 2), m.point_value)
      .input('min_redeem_points', sql.Int, m.min_redeem_points)
      .input('max_redeem_pct', sql.Decimal(5, 2), m.max_redeem_pct)
      // enabled_at restarts each time points are switched on: bills from before
      // never back-earn.
      .query(`
        MERGE loyalty_settings WITH (HOLDLOCK) AS t
        USING (SELECT @business_id AS business_id) AS s ON t.business_id = s.business_id
        WHEN NOT MATCHED THEN
          INSERT (business_id, enabled, enabled_at, earn_points, earn_per_amount, point_value,
                  min_redeem_points, max_redeem_pct)
          VALUES (@business_id, @enabled, CASE WHEN @enabled = 1 THEN GETUTCDATE() END, @earn_points,
                  @earn_per_amount, @point_value, @min_redeem_points, @max_redeem_pct)
        WHEN MATCHED THEN
          UPDATE SET enabled_at = CASE WHEN @enabled = 1 AND t.enabled = 0 THEN GETUTCDATE() ELSE t.enabled_at END,
                     enabled = @enabled, earn_points = @earn_points, earn_per_amount = @earn_per_amount,
                     point_value = @point_value, min_redeem_points = @min_redeem_points,
                     max_redeem_pct = @max_redeem_pct, updated_at = GETUTCDATE();`);
    return res.json(await loyalty.getSettings(req.user.business_id));
  } catch (err) {
    logger.error({ err }, 'loyalty settings save error');
    return res.status(500).json({ error: 'Failed to save loyalty settings' });
  }
});

// GET /api/loyalty/lookup?phone= — balance for the billing screen.
// { enabled, points, point_value, min_redeem_points, max_redeem_pct }
router.get('/lookup', async (req, res) => {
  try {
    await poolConnect;
    const s = await loyalty.getSettings(req.user.business_id);
    const phone = canonicalPhone(req.query.phone);
    let points = 0;
    if (s.enabled && phone) {
      loyalty.sweep(req.user.business_id);
      const r = await pool.request()
        .input('business_id', sql.UniqueIdentifier, req.user.business_id)
        .input('phone', sql.NVarChar(20), phone)
        .query(`SELECT ISNULL(SUM(l.points), 0) AS points
                FROM customers c JOIN loyalty_ledger l ON l.customer_id = c.id
                WHERE c.business_id = @business_id AND c.phone = @phone`);
      points = r.recordset[0].points;
    }
    return res.json({
      enabled: s.enabled, points, point_value: Number(s.point_value),
      min_redeem_points: s.min_redeem_points, max_redeem_pct: Number(s.max_redeem_pct),
    });
  } catch (err) {
    logger.error({ err }, 'loyalty lookup error');
    return res.status(500).json({ error: 'Failed to load points' });
  }
});

// GET /api/loyalty/customers/:id — balance + latest 50 ledger rows (owner).
router.get('/customers/:id', ownerOnly, async (req, res) => {
  if (!UUID_RE.test(req.params.id)) return res.status(404).json({ error: 'Customer not found' });
  try {
    await poolConnect;
    loyalty.sweep(req.user.business_id);
    const r = await pool.request()
      .input('id', sql.UniqueIdentifier, req.params.id)
      .input('business_id', sql.UniqueIdentifier, req.user.business_id)
      .query(`
        SELECT id FROM customers WHERE id = @id AND business_id = @business_id;
        SELECT TOP 50 kind, points, note, bill_id, created_at FROM loyalty_ledger
        WHERE customer_id = @id AND business_id = @business_id ORDER BY created_at DESC;
        SELECT ISNULL(SUM(points), 0) AS balance FROM loyalty_ledger
        WHERE customer_id = @id AND business_id = @business_id;`);
    if (!r.recordsets[0].length) return res.status(404).json({ error: 'Customer not found' });
    return res.json({ balance: r.recordsets[2][0].balance, ledger: r.recordsets[1] });
  } catch (err) {
    logger.error({ err }, 'loyalty ledger error');
    return res.status(500).json({ error: 'Failed to load points' });
  }
});

// POST /api/loyalty/customers/:id/adjust  { points, note } — owner; +/- points.
router.post('/customers/:id/adjust', ownerOnly, async (req, res) => {
  if (!UUID_RE.test(req.params.id)) return res.status(404).json({ error: 'Customer not found' });
  const points = Number((req.body || {}).points);
  const note = String((req.body || {}).note || '').trim().slice(0, 200);
  if (!Number.isInteger(points) || points === 0 || Math.abs(points) > 1000000) {
    return res.status(400).json({ error: 'points must be a non-zero whole number' });
  }
  if (!note) return res.status(400).json({ error: 'note is required' });
  try {
    await poolConnect;
    const r = await pool.request()
      .input('id', sql.UniqueIdentifier, req.params.id)
      .input('business_id', sql.UniqueIdentifier, req.user.business_id)
      .input('points', sql.Int, points)
      .input('note', sql.NVarChar(200), note)
      .input('by', sql.UniqueIdentifier, req.user.user_id)
      .query(`
        INSERT INTO loyalty_ledger (business_id, customer_id, kind, points, note, created_by)
        SELECT @business_id, id, 'adjust', @points, @note, @by FROM customers
        WHERE id = @id AND business_id = @business_id;`);
    if (!r.rowsAffected[0]) return res.status(404).json({ error: 'Customer not found' });
    return res.json({ balance: await loyalty.balanceOf(req.params.id) });
  } catch (err) {
    logger.error({ err }, 'loyalty adjust error');
    return res.status(500).json({ error: 'Failed to adjust points' });
  }
});

module.exports = router;
