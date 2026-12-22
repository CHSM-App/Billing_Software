const express = require('express');
const { pool, poolConnect, sql } = require('../db');
const { requireAuth } = require('../auth');
const logger = require('../logger');
const { broadcast } = require('../realtime');
const { BILL_ITEMS_JOIN, BILL_ITEMS_ORDER } = require('../billItemsOrder');

const router = express.Router();

// Viewing the kitchen queue is open to any authenticated role (owner,
// kitchen chef, waiter) — everyone on staff may want to check order status.

// Who may move a dish where — per role, target status → statuses it may be
// moved FROM:
//   * the kitchen chef ticks dishes pending <-> ready, and may send any dish
//     (delivered included) back to pending to re-cook it — but never marks a
//     delivered dish "ready", which would undo the delivery;
//   * everyone else (owner, cashier, captain) marks a READY dish delivered once
//     it reaches the table, or undoes that back to ready.
//   * a retail shop has no kitchen: staff simply tick an item off its order
//     (stored as delivered) straight from pending, and untick it again.
const ROLE_RULES = {
  kitchen: { pending: ['pending', 'ready', 'delivered'], ready: ['pending', 'ready'] },
  other: { delivered: ['ready', 'delivered'], ready: ['ready', 'delivered'] },
  retail: { delivered: ['pending', 'delivered'], pending: ['pending', 'delivered'] },
};

const VALID_KITCHEN_STATUSES = ['pending', 'ready', 'delivered'];

// GET /api/kitchen/orders
// Active orders for the kitchen: draft bills (an order that has not been paid),
// with their line items and per-item kitchen status. Oldest order first so the
// kitchen works through the queue in arrival order.
router.get('/orders', requireAuth, async (req, res) => {
  try {
    await poolConnect;

    const billsResult = await pool.request()
      .input('business_id', sql.UniqueIdentifier, req.user.business_id)
      .query(`
        SELECT b.id, b.bill_number, b.order_no, b.table_id, b.customer_name, b.created_at,
               -- The customer's instruction ("no onions", "extra spicy"). The
               -- kitchen is the one place that has to act on it.
               b.notes,
               t.table_number
        FROM bills b
        LEFT JOIN tables t ON t.id = b.table_id AND t.business_id = b.business_id
        WHERE b.business_id = @business_id AND b.status = 'draft'
        ORDER BY b.created_at ASC
      `);

    if (billsResult.recordset.length === 0) return res.json([]);

    const billIds = billsResult.recordset.map((b) => b.id);
    const names = billIds.map((_, i) => `@p${i}`);
    const itemsReq = pool.request();
    billIds.forEach((id, i) => itemsReq.input(`p${i}`, sql.UniqueIdentifier, id));

    const itemsResult = await itemsReq.query(`
      SELECT bi.id, bi.bill_id, bi.item_name, bi.quantity, bi.kitchen_status, bi.kitchen_done_at,
             bi.source, bi.diner_name, bi.diner_phone
      FROM bill_items bi
      ${BILL_ITEMS_JOIN}
      WHERE bi.bill_id IN (${names.join(',')})
      ${BILL_ITEMS_ORDER}
    `);

    const itemsByBill = {};
    for (const item of itemsResult.recordset) {
      (itemsByBill[item.bill_id] ||= []).push(item);
    }

    // Backward compatibility with app versions released before "delivered"
    // existed (≤ 1.1.12). They treat only 'ready' as done and know nothing
    // else, so unless the caller says it understands 'delivered' (the current
    // app sends ?statuses=delivered), a delivered dish is reported as 'ready' —
    // which, from the kitchen's side, it is. Without this an old kitchen
    // display showed delivered dishes as un-cooked.
    const knowsDelivered = req.query.statuses === 'delivered';

    const orders = billsResult.recordset.map((b) => {
      const items = itemsByBill[b.id] || [];
      // all_ready keeps its original meaning (every dish cooked) — old apps
      // split Pending/Completed on it. all_delivered (every dish served) is
      // what the current app uses for its Completed tab.
      const allReady = items.length > 0 &&
        items.every((i) => i.kitchen_status === 'ready' || i.kitchen_status === 'delivered');
      const allDelivered = items.length > 0 &&
        items.every((i) => i.kitchen_status === 'delivered');
      const outItems = knowsDelivered ? items : items.map((i) => (
        i.kitchen_status === 'delivered' ? { ...i, kitchen_status: 'ready' } : i));
      return { ...b, items: outItems, all_ready: allReady, all_delivered: allDelivered };
    });

    return res.json(orders);
  } catch (err) {
    logger.error({ err }, 'Get kitchen orders error');
    return res.status(500).json({ error: 'Failed to fetch kitchen orders' });
  }
});

// PUT /api/kitchen/items/:id
// Move a single dish between pending / ready / delivered, within the caller's
// role rules (see ROLE_RULES). Scoped to the caller's business via the parent
// bill so nobody can touch another business's orders.
router.put('/items/:id', requireAuth, async (req, res) => {
  const { kitchen_status } = req.body;

  if (!VALID_KITCHEN_STATUSES.includes(kitchen_status)) {
    return res.status(400).json({ error: `kitchen_status must be one of: ${VALID_KITCHEN_STATUSES.join(', ')}` });
  }
  try {
    await poolConnect;

    // The access token carries no business type, so look it up — only for
    // floor staff, whose rules differ between a restaurant and a retail shop.
    let rules = ROLE_RULES.kitchen;
    if (req.user.role !== 'kitchen') {
      const biz = await pool.request()
        .input('business_id', sql.UniqueIdentifier, req.user.business_id)
        .query('SELECT business_type FROM businesses WHERE id = @business_id');
      rules = biz.recordset[0]?.business_type === 'retail'
        ? ROLE_RULES.retail
        : ROLE_RULES.other;
    }
    const fromStatuses = rules[kitchen_status];
    if (!fromStatuses) {
      return res.status(403).json({
        error: req.user.role === 'kitchen'
          ? 'The kitchen cannot mark items delivered'
          : 'Only the kitchen can mark items ready or pending',
      });
    }

    const request = pool.request()
      .input('id', sql.UniqueIdentifier, req.params.id)
      .input('business_id', sql.UniqueIdentifier, req.user.business_id)
      .input('kitchen_status', sql.NVarChar(20), kitchen_status)
      .input('now', sql.DateTime2, new Date());
    fromStatuses.forEach((s, i) => request.input(`from${i}`, sql.NVarChar(20), s));

    // kitchen_done_at is when the dish became ready: cleared on pending, kept
    // when it is later delivered (or un-delivered) rather than reset.
    const result = await request.query(`
        UPDATE bi
        SET bi.kitchen_status = @kitchen_status,
            bi.kitchen_done_at = CASE WHEN @kitchen_status = 'pending' THEN NULL
                                      ELSE COALESCE(bi.kitchen_done_at, @now) END
        OUTPUT INSERTED.id, INSERTED.bill_id, INSERTED.item_name,
               INSERTED.quantity, INSERTED.kitchen_status, INSERTED.kitchen_done_at
        FROM bill_items bi
        JOIN bills b ON b.id = bi.bill_id
        WHERE bi.id = @id AND b.business_id = @business_id
          AND bi.kitchen_status IN (${fromStatuses.map((_, i) => `@from${i}`).join(', ')})
      `);

    if (result.rowsAffected[0] === 0) {
      // Missing, another business's, or not in a status this role may move it
      // from (e.g. delivering a dish the kitchen has not marked ready yet).
      return res.status(404).json({ error: 'Order item not found or not ready for this change' });
    }

    // Real-time: tell every device in this business to refresh the kitchen view,
    // so a cashier/server (not just the chef who tapped) sees the change live.
    broadcast(req.user.business_id, { type: 'kitchen' });

    return res.json(result.recordset[0]);
  } catch (err) {
    logger.error({ err }, 'Mark kitchen item error');
    return res.status(500).json({ error: 'Failed to update order item' });
  }
});

// ── Kitchen Order Tickets ───────────────────────────────────────────────────
// Issued by the server (kots.js) whenever a held order changes; printed by the
// one device set as the KOT printer, which claims each slip first so two
// printers never both print it.

// A claim not finished in this long is the device having died mid-print; the
// slip goes back up for grabs.
const CLAIM_TIMEOUT_SEC = 60;

// What a slip needs, beyond its dishes. order_type: online (store order),
// dine_in (has a table), else parcel. sent_by: the staff member, or null for a
// QR diner / online customer.
const KOT_SELECT = `
  SELECT k.id, k.bill_id, k.kot_no, k.kind, k.reason, k.created_at,
         k.claimed_at, k.printed_at, k.failed_at, k.acknowledged_at, k.reprinted_at,
         b.order_no, b.customer_name, b.notes, b.status AS bill_status,
         t.table_number, u.name AS sent_by,
         -- Which round this is for the table (1 = first order, 2 = first
         -- add-on, …); cancels are not rounds. Backfilled history counts.
         (SELECT COUNT(*) FROM kots r WHERE r.bill_id = k.bill_id
            AND r.kind <> 'cancel' AND r.created_at <= k.created_at) AS round,
         -- The slip before this one, so an add-on can say what it adds to.
         (SELECT TOP 1 p.kot_no FROM kots p WHERE p.bill_id = k.bill_id
            AND p.kot_no > 0 AND p.created_at < k.created_at
          ORDER BY p.created_at DESC) AS prev_kot_no,
         CASE WHEN EXISTS (SELECT 1 FROM online_orders o WHERE o.bill_id = b.id) THEN 'online'
              WHEN b.table_id IS NOT NULL THEN 'dine_in'
              ELSE 'parcel' END AS order_type
  FROM kots k
  JOIN bills b ON b.id = k.bill_id
  LEFT JOIN tables t ON t.id = b.table_id AND t.business_id = b.business_id
  LEFT JOIN users u ON u.id = k.created_by`;

/** Attach each KOT's dishes, in one query. */
async function withKotItems(kots) {
  if (kots.length === 0) return kots;
  const req = pool.request();
  const names = kots.map((k, i) => {
    req.input(`k${i}`, sql.UniqueIdentifier, k.id);
    return `@k${i}`;
  });
  const items = await req.query(`
    SELECT kot_id, item_name, quantity FROM kot_items
    WHERE kot_id IN (${names.join(',')})
    ORDER BY item_name`);
  const byKot = {};
  for (const it of items.recordset) {
    (byKot[String(it.kot_id).toLowerCase()] ||= []).push({
      item_name: it.item_name,
      quantity: Number(it.quantity),
    });
  }
  return kots.map((k) => ({ ...k, items: byKot[String(k.id).toLowerCase()] || [] }));
}

// GET /api/kitchen/kots?status=unprinted   — the KOT printer's queue
// GET /api/kitchen/kots?bill_id=…          — one order's KOTs (status, reprint)
// Backfilled rounds (kot_no 0, migration 096) are history, never shown.
router.get('/kots', requireAuth, async (req, res) => {
  try {
    await poolConnect;
    const request = pool.request()
      .input('business_id', sql.UniqueIdentifier, req.user.business_id);
    const where = ['k.business_id = @business_id', 'k.kot_no > 0'];
    if (req.query.status === 'unprinted') {
      // ponytail: a slip unprinted for 12h is yesterday's service; printing it
      // now would only confuse the kitchen. Shop-hours aware cutoff if needed.
      where.push('k.printed_at IS NULL',
        'k.created_at >= DATEADD(HOUR, -12, SYSUTCDATETIME())');
    } else if (req.query.bill_id) {
      request.input('bill_id', sql.UniqueIdentifier, req.query.bill_id);
      where.push('k.bill_id = @bill_id');
    } else {
      return res.status(400).json({ error: 'status=unprinted or bill_id is required' });
    }
    const result = await request.query(
      `${KOT_SELECT} WHERE ${where.join(' AND ')} ORDER BY k.created_at ASC`);
    return res.json(await withKotItems(result.recordset));
  } catch (err) {
    logger.error({ err }, 'Get KOTs error');
    return res.status(500).json({ error: 'Failed to fetch KOTs' });
  }
});

// POST /api/kitchen/kots/:id/claim  { device_id }
// 200 = this device prints it; 409 = another device has it, or it is printed.
router.post('/kots/:id/claim', requireAuth, async (req, res) => {
  const deviceId = String((req.body && req.body.device_id) || '').slice(0, 64);
  if (!deviceId) return res.status(400).json({ error: 'device_id is required' });
  try {
    await poolConnect;
    const result = await pool.request()
      .input('id', sql.UniqueIdentifier, req.params.id)
      .input('business_id', sql.UniqueIdentifier, req.user.business_id)
      .input('device', sql.NVarChar(64), deviceId)
      .input('timeout', sql.Int, CLAIM_TIMEOUT_SEC)
      .query(`
        UPDATE kots SET claimed_at = SYSUTCDATETIME(), claimed_by = @device
        WHERE id = @id AND business_id = @business_id AND printed_at IS NULL
          AND (claimed_at IS NULL OR claimed_by = @device
               OR claimed_at < DATEADD(SECOND, -@timeout, SYSUTCDATETIME()))`);
    if (result.rowsAffected[0] === 0) {
      return res.status(409).json({ error: 'Already printed or being printed' });
    }
    return res.json({ success: true });
  } catch (err) {
    logger.error({ err }, 'Claim KOT error');
    return res.status(500).json({ error: 'Failed to claim KOT' });
  }
});

/**
 * One state change on a KOT, then a 'kot' broadcast so order screens update
 * their printed / waiting badge. `guard` narrows which rows it may touch.
 */
function kotUpdate(route, set, guard = '', withDevice = false) {
  router.post(`/kots/:id/${route}`, requireAuth, async (req, res) => {
    try {
      await poolConnect;
      const request = pool.request()
        .input('id', sql.UniqueIdentifier, req.params.id)
        .input('business_id', sql.UniqueIdentifier, req.user.business_id);
      if (withDevice) {
        request.input('device', sql.NVarChar(64),
          String((req.body && req.body.device_id) || '').slice(0, 64));
      }
      const result = await request.query(`
        UPDATE kots SET ${set}
        WHERE id = @id AND business_id = @business_id ${guard}`);
      if (result.rowsAffected[0] === 0) {
        return res.status(404).json({ error: 'KOT not found' });
      }
      broadcast(req.user.business_id, { type: 'kot' });
      return res.json({ success: true });
    } catch (err) {
      logger.error({ err, route }, 'KOT update error');
      return res.status(500).json({ error: 'Failed to update KOT' });
    }
  });
}

// Printed: only by the device holding the claim, so a late report from a
// device that lost it cannot mark someone else's slip done.
kotUpdate('printed', 'printed_at = SYSUTCDATETIME(), failed_at = NULL',
  'AND claimed_by = @device', true);
// Failed: let go of the claim so the next attempt (any device) can retry.
kotUpdate('failed', 'failed_at = SYSUTCDATETIME(), claimed_at = NULL, claimed_by = NULL',
  'AND claimed_by = @device AND printed_at IS NULL', true);
// Reprint (any staff): back in the KOT printer's queue.
kotUpdate('reprint',
  'printed_at = NULL, claimed_at = NULL, claimed_by = NULL, failed_at = NULL, reprinted_at = SYSUTCDATETIME()');
// The kitchen has seen a cancellation; the Kitchen screen stops flagging it.
kotUpdate('ack', 'acknowledged_at = SYSUTCDATETIME()',
  "AND kind = 'cancel' AND acknowledged_at IS NULL");

module.exports = router;
