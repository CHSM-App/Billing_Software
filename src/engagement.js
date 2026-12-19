// =============================================================================
// engagement.js — the daily job that messages customers at the right moment.
//
//   birthday / anniversary — N days ahead, once a year.
//   yearly                 — customers who visit about once a year: invited a
//                            couple of weeks before their expected next visit.
//   miss_you               — a customer who has been away much longer than THEIR
//                            OWN usual gap (1.5x their median; a fixed number of
//                            days when we do not know their rhythm yet). One
//                            message per lapse.
//
// Everything is opt-in per business and per automation (migration 088). Safety:
//   * opted-out customers are never messaged;
//   * a unique (customer, kind, dedupe_key) row makes a second run a no-op;
//   * a per-customer cap (max_per_30d) and the business's daily cap — shared
//     with manual campaigns — both apply;
//   * rows are queued first, then sent through the same path as manual
//     campaigns (routes/customers.js sendQueued).
//
// "Today" is the Indian calendar day (IST) — the app's users are in India.
// shortcut: one fixed timezone, no per-business send hour — the job sends
// whenever it is triggered; add a timezone column if a business abroad needs it.
// =============================================================================

const { pool, poolConnect, sql } = require('./db');
const { billPhoneMatch, customersAllowed } = require('./customers');
const logger = require('./logger');
const loyalty = require('./loyalty');

const KINDS = ['birthday', 'anniversary', 'yearly', 'miss_you', 'regular', 'new_dish']; // send priority
const DAY = 864e5;

const DEFAULT_TEMPLATES = {
  birthday: 'Hi {name}, your birthday is coming up! 🎂 We would love to celebrate with you — visit us this week and enjoy a special treat.',
  anniversary: 'Hi {name}, happy anniversary in advance! 💐 Come celebrate with us — we will make it special.',
  yearly: 'Hi {name}, it has been a while — your yearly visit is coming up! We would love to host you again.',
  miss_you: 'Hi {name}, we miss you! 😊 It has been a while — come back and see us soon.',
  new_dish: 'Hi {name}, you love our {category}! Try our new {item} at {shop} 😋',
  regular: 'Hi {name}, thank you for being a regular at {shop}! 🙏 We love having you.',
};

const render = (body, vars) =>
  String(body).replace(/\{(name|shop|points|table|item|category|bonus|offer)\}/g, (_, k) => String(vars[k] ?? ''));

const isRestaurant = (type) => String(type || '').startsWith('restaurant');

// Retail wording: no tables, "offer" not "treat". Restaurants get everyone on a new dish.
const RETAIL_TEMPLATES = {
  birthday: 'Hi {name}, your birthday is coming up! 🎂 Visit {shop} this week for a special birthday offer.',
  anniversary: 'Hi {name}, happy anniversary in advance! 💐 Visit {shop} for a special offer just for you.',
  new_dish: 'Hi {name}, new arrival at {shop}: {item}! Come take a look 😊',
};
const RESTAURANT_REGULAR = 'Hi {name}, thank you for being our regular at {shop}! 🙏 Your favourite {item} is always waiting for you.';
const RESTAURANT_NEW_DISH = 'Hi {name}, we have a new dish at {shop}: {item}! Come and try it 😋';
const defaultsFor = (type) => ({
  ...DEFAULT_TEMPLATES,
  ...(isRestaurant(type) ? { new_dish: RESTAURANT_NEW_DISH, regular: RESTAURANT_REGULAR } : RETAIL_TEMPLATES),
});

// What we suggest switching on, by business type. The owner still presses Save:
// nothing is sent until they do (each message costs money).
const recommendedFor = (type) => (isRestaurant(type)
  ? { birthday_on: true, anniversary_on: true, miss_you_on: true, yearly_on: true, new_dish_on: true,
      regular_on: true, birthday_bonus: 100, anniversary_bonus: 100, regular_bonus: 50 }
  : { birthday_on: true, anniversary_on: true, miss_you_on: true, yearly_on: true, new_dish_on: false,
      regular_on: true, birthday_bonus: 50, anniversary_bonus: 50, regular_bonus: 0 });

/** The Indian calendar day of `now`, as a UTC-midnight Date. */
function istDay(now) {
  const d = new Date(now.getTime() + 330 * 60000);
  return new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()));
}
const ymd = (d) => d.toISOString().slice(0, 10);

function median(nums) {
  const a = [...nums].sort((x, y) => x - y);
  const m = a.length >> 1;
  return a.length % 2 ? a[m] : (a[m - 1] + a[m]) / 2;
}

/**
 * Should this customer get a yearly invite or a miss-you now?
 * `visits` = dates of their finalized bills (any order). Returns
 * { kind, key } or null. Pure — the whole "smart" decision lives here.
 */
function visitDue(visits, now, s) {
  const days = [...new Set(visits.map((v) => Math.floor(istDay(new Date(v)).getTime() / DAY)))]
    .sort((a, b) => a - b);
  if (!days.length) return null;
  const today = Math.floor(istDay(now).getTime() / DAY);
  const last = days[days.length - 1];
  const gaps = days.slice(1).map((d, i) => d - days[i]);
  const away = today - last;
  const lastKey = ymd(new Date(last * DAY));

  const m = gaps.length ? median(gaps) : null;
  if (m !== null && m >= 300 && m <= 420) {
    const expected = last + Math.round(m);
    if (s.yearly_on && today >= expected - s.yearly_days_before && today <= expected + 30) {
      return { kind: 'yearly', key: `yearly:${new Date(expected * DAY).getUTCFullYear()}` };
    }
    return null; // a yearly visitor is not "missed" after a few months
  }
  const threshold = gaps.length >= 2 ? Math.max(21, Math.round(m * 1.5)) : s.miss_you_fallback_days;
  if (s.miss_you_on && away >= threshold && away <= 365) {
    return { kind: 'miss_you', key: `miss:${lastKey}` };
  }
  return null;
}

async function getSettings(businessId) {
  const r = await pool.request().input('b', sql.UniqueIdentifier, businessId)
    .query(`SELECT * FROM engagement_settings WHERE business_id = @b;
            SELECT kind, body FROM engagement_templates WHERE business_id = @b;
            SELECT business_type FROM businesses WHERE id = @b;`);
  const row = r.recordsets[0][0] || {};
  const type = r.recordsets[2]?.[0]?.business_type;
  const flag = (k) => !!row[k];
  return {
    birthday_on: flag('birthday_on'), anniversary_on: flag('anniversary_on'),
    miss_you_on: flag('miss_you_on'), yearly_on: flag('yearly_on'), new_dish_on: flag('new_dish_on'), regular_on: flag('regular_on'), points_msg_on: flag('points_msg_on'),
    birthday_days_before: row.birthday_days_before ?? 7,
    miss_you_fallback_days: row.miss_you_fallback_days ?? 45,
    yearly_days_before: row.yearly_days_before ?? 14,
    max_per_30d: row.max_per_30d ?? 4,
    birthday_bonus: row.birthday_bonus ?? 0, anniversary_bonus: row.anniversary_bonus ?? 0,
    offer_type: row.offer_type === 'flat' ? 'flat' : 'percent', offer_valid_days: row.offer_valid_days ?? 7,
    offer_max: row.offer_max ?? 0, birthday_offer: row.birthday_offer ?? 0,
    anniversary_offer: row.anniversary_offer ?? 0, regular_offer: row.regular_offer ?? 0,
    regular_bonus: row.regular_bonus ?? 0, regular_min_visits: row.regular_min_visits ?? 3,
    business_type: type,
    templates: { ...defaultsFor(type), ...Object.fromEntries(r.recordsets[1].map((t) => [t.kind, t.body])) },
  };
}

// Customers whose birthday / anniversary falls in the next `daysBefore` days
// (a window, so a day the job did not run costs nothing). `key` is the year of
// the occurrence being invited to — the once-a-year dedupe.
async function dateCandidates(businessId, column, today, daysBefore) {
  const years = new Map(); // 'm-d' -> year of that occurrence
  for (let i = 0; i <= daysBefore; i++) {
    const t = new Date(today.getTime() + i * DAY);
    years.set(`${t.getUTCMonth() + 1}-${t.getUTCDate()}`, t.getUTCFullYear());
  }
  const req = pool.request().input('b', sql.UniqueIdentifier, businessId);
  const match = [...years.keys()].map((md, i) => {
    const [m, d] = md.split('-');
    req.input(`m${i}`, sql.Int, Number(m)).input(`d${i}`, sql.Int, Number(d));
    return `(MONTH(${column}) = @m${i} AND DAY(${column}) = @d${i})`;
  }).join(' OR ');
  const r = await req.query(`SELECT id, phone, name, MONTH(${column}) AS m, DAY(${column}) AS d,
                   (SELECT ISNULL(SUM(points), 0) FROM loyalty_ledger WHERE customer_id = customers.id) AS points
            FROM customers
            WHERE business_id = @b AND opted_out = 0 AND ${column} IS NOT NULL AND (${match})`);
  return r.recordset.map((c) => ({ ...c, year: years.get(`${c.m}-${c.d}`) }));
}

// Customers who could be due for a visit-based message, with their visit dates.
async function visitCandidates(businessId, now) {
  const r = await pool.request()
    .input('b', sql.UniqueIdentifier, businessId)
    .input('since', sql.DateTime2, new Date(now.getTime() - 800 * DAY))
    .query(`
      SELECT c.id, c.phone, c.name, v.created_at,
             (SELECT ISNULL(SUM(points), 0) FROM loyalty_ledger WHERE customer_id = c.id) AS points
      FROM customers c
      CROSS APPLY (
        SELECT TOP 12 b.created_at FROM bills b
        WHERE b.business_id = c.business_id AND ${billPhoneMatch('c.phone')}
          AND b.status = 'finalized' AND b.created_at >= @since
        ORDER BY b.created_at DESC) v
      WHERE c.business_id = @b AND c.opted_out = 0`);
  const by = new Map();
  for (const row of r.recordset) {
    const e = by.get(row.id) || { id: row.id, phone: row.phone, name: row.name, points: row.points, visits: [] };
    e.visits.push(row.created_at);
    by.set(row.id, e);
  }
  return [...by.values()];
}

/**
 * The table a customer keeps choosing: 3+ visits to it and at least half of
 * their table visits. `rows` = [{ table_number, n }]. Pure.
 */
function pickTable(rows) {
  const total = rows.reduce((t, r) => t + r.n, 0);
  const top = rows.reduce((a, r) => (!a || r.n > a.n ? r : a), null);
  return top && top.n >= 3 && top.n * 2 >= total ? top.table_number : null;
}

// customer id (lowercase) -> favourite table number, for the given customers.
async function favouriteTables(businessId, ids) {
  const out = new Map();
  if (!ids.length) return out;
  const req = pool.request().input('b', sql.UniqueIdentifier, businessId);
  const list = ids.map((id, i) => { req.input(`c${i}`, sql.UniqueIdentifier, id); return `@c${i}`; }).join(',');
  const r = await req.query(`
    SELECT c.id, t.table_number, COUNT(*) AS n
    FROM customers c
    JOIN bills b ON b.business_id = c.business_id AND ${billPhoneMatch('c.phone')}
                AND b.status = 'finalized' AND b.table_id IS NOT NULL
    JOIN tables t ON t.id = b.table_id
    WHERE c.business_id = @b AND c.id IN (${list})
    GROUP BY c.id, t.table_number`);
  const by = new Map();
  for (const row of r.recordset) {
    const k = String(row.id).toLowerCase();
    by.set(k, [...(by.get(k) || []), row]);
  }
  for (const [k, rows] of by) { const t = pickTable(rows); if (t) out.set(k, t); }
  return out;
}

// Customers whose most-bought category (last 180 days) matches a dish added in
// the last 7 days. One entry per customer: { ...customer, item, category, itemId }.
async function newDishCandidates(businessId, now, everyone = false) {
  const items = (await pool.request().input('b', sql.UniqueIdentifier, businessId)
    .input('since', sql.DateTime2, new Date(now.getTime() - 7 * DAY)).query(`
      SELECT id, name, category FROM items
      WHERE business_id = @b AND is_active = 1 AND category IS NOT NULL AND created_at >= @since
      ORDER BY created_at DESC`)).recordset;
  if (!items.length) return [];
  if (everyone) {
    // Restaurant: a new dish goes to every customer who ate here in the last 180 days.
    const all = await pool.request().input('b', sql.UniqueIdentifier, businessId)
      .input('since', sql.DateTime2, new Date(now.getTime() - 180 * DAY)).query(`
        SELECT c.id, c.phone, c.name,
               (SELECT ISNULL(SUM(points), 0) FROM loyalty_ledger WHERE customer_id = c.id) AS points
        FROM customers c
        WHERE c.business_id = @b AND c.opted_out = 0 AND EXISTS (
          SELECT 1 FROM bills b WHERE b.business_id = c.business_id AND ${billPhoneMatch('c.phone')}
            AND b.status = 'finalized' AND b.created_at >= @since)`);
    return all.recordset.map((c) => ({ ...c, item: items[0].name, category: items[0].category, itemId: items[0].id }));
  }
  const byCat = new Map();
  for (const i of items) if (!byCat.has(i.category.toLowerCase())) byCat.set(i.category.toLowerCase(), i);
  const r = await pool.request().input('b', sql.UniqueIdentifier, businessId)
    .input('since', sql.DateTime2, new Date(now.getTime() - 180 * DAY)).query(`
      SELECT id, phone, name, category, points FROM (
        SELECT c.id, c.phone, c.name, i.category,
               (SELECT ISNULL(SUM(points), 0) FROM loyalty_ledger WHERE customer_id = c.id) AS points,
               ROW_NUMBER() OVER (PARTITION BY c.id ORDER BY SUM(bi.quantity) DESC) AS rn
        FROM customers c
        JOIN bills b ON b.business_id = c.business_id AND ${billPhoneMatch('c.phone')}
                    AND b.status = 'finalized' AND b.created_at >= @since
        JOIN bill_items bi ON bi.bill_id = b.id
        JOIN items i ON i.id = bi.item_id AND i.category IS NOT NULL
        WHERE c.business_id = @b AND c.opted_out = 0
        GROUP BY c.id, c.phone, c.name, i.category) x
      WHERE rn = 1`);
  // Size match (clothes, shoes): a new item with sizes goes only to customers who
  // usually buy one of them. A size is "usual" after 2+ purchases in that category
  // (one-off gifts don't count); no size history = no filter.
  const newSizes = new Map();
  for (const v of (await pool.request().input('b', sql.UniqueIdentifier, businessId)
    .input('since', sql.DateTime2, new Date(now.getTime() - 7 * DAY)).query(`
      SELECT v.item_id, v.label FROM item_variants v JOIN items i ON i.id = v.item_id
      WHERE i.business_id = @b AND i.created_at >= @since AND v.is_active = 1
        AND (v.stock_quantity IS NULL OR v.stock_quantity > 0)`)).recordset) {
    const k = String(v.item_id).toLowerCase();
    newSizes.set(k, [...(newSizes.get(k) || []), String(v.label).toLowerCase()]);
  }
  const usual = new Map();
  if (newSizes.size) {
    for (const u of (await pool.request().input('b', sql.UniqueIdentifier, businessId)
      .input('since', sql.DateTime2, new Date(now.getTime() - 180 * DAY)).query(`
        SELECT c.id, i.category, v.label
        FROM customers c
        JOIN bills b ON b.business_id = c.business_id AND ${billPhoneMatch('c.phone')}
                    AND b.status = 'finalized' AND b.created_at >= @since
        JOIN bill_items bi ON bi.bill_id = b.id
        JOIN items i ON i.id = bi.item_id AND i.category IS NOT NULL
        JOIN item_variants v ON v.id = bi.variant_id
        WHERE c.business_id = @b
        GROUP BY c.id, i.category, v.label HAVING COUNT(*) >= 2`)).recordset) {
      const k = String(u.id).toLowerCase() + '|' + String(u.category).toLowerCase();
      usual.set(k, [...(usual.get(k) || []), String(u.label).toLowerCase()]);
    }
  }
  return r.recordset.flatMap((c) => {
    const item = byCat.get(String(c.category).toLowerCase());
    if (!item) return [];
    const have = usual.get(String(c.id).toLowerCase() + '|' + String(c.category).toLowerCase());
    const sizes = newSizes.get(String(item.id).toLowerCase());
    if (have && sizes && !sizes.some((s) => have.includes(s))) return [];
    return [{ ...c, item: item.name, itemId: item.id }];
  });
}

// Customers with at least `minVisits` finalized bills in the last 90 days, plus the
// item they bought most in the last 180 days (their favourite; null if none).
async function regularCandidates(businessId, now, minVisits) {
  const r = await pool.request().input('b', sql.UniqueIdentifier, businessId)
    .input('min', sql.Int, minVisits)
    .input('s90', sql.DateTime2, new Date(now.getTime() - 90 * DAY))
    .input('s180', sql.DateTime2, new Date(now.getTime() - 180 * DAY)).query(`
      WITH v AS (
        SELECT c.id, c.phone, c.name,
               (SELECT ISNULL(SUM(points), 0) FROM loyalty_ledger WHERE customer_id = c.id) AS points
        FROM customers c
        JOIN bills b ON b.business_id = c.business_id AND ${billPhoneMatch('c.phone')}
                    AND b.status = 'finalized' AND b.created_at >= @s90
        WHERE c.business_id = @b AND c.opted_out = 0
        GROUP BY c.id, c.phone, c.name HAVING COUNT(*) >= @min),
      f AS (
        SELECT c.id, bi.item_name,
               ROW_NUMBER() OVER (PARTITION BY c.id ORDER BY SUM(bi.quantity) DESC) AS rn
        FROM customers c
        JOIN bills b ON b.business_id = c.business_id AND ${billPhoneMatch('c.phone')}
                    AND b.status = 'finalized' AND b.created_at >= @s180
        JOIN bill_items bi ON bi.bill_id = b.id
        WHERE c.business_id = @b AND c.id IN (SELECT id FROM v)
        GROUP BY c.id, bi.item_name)
      SELECT v.*, f.item_name AS item FROM v LEFT JOIN f ON f.id = v.id AND f.rn = 1`);
  return r.recordset;
}

async function dailyRemaining(businessId) {
  const r = await pool.request().input('b', sql.UniqueIdentifier, businessId).query(`
    SELECT COUNT(*) AS used,
           (SELECT is_trial FROM subscriptions WHERE business_id = @b) AS is_trial
    FROM campaign_messages
    WHERE business_id = @b AND status IN ('queued', 'sent', 'failed')
      AND created_at >= CAST(CAST(GETUTCDATE() AS DATE) AS DATETIME2)`);
  const limit = r.recordset[0].is_trial
    ? (parseInt(process.env.CAMPAIGN_TRIAL_DAILY_LIMIT, 10) || 25)
    : (parseInt(process.env.CAMPAIGN_DAILY_LIMIT, 10) || 500);
  return Math.max(0, limit - r.recordset[0].used);
}

/**
 * Queue (and start sending) this business's due messages. Returns
 * { queued, byKind }. Never throws past the caller's try/catch for one business.
 */
async function runBusiness(businessId, now = new Date()) {
  await poolConnect;
  const s = await getSettings(businessId);
  if (!KINDS.some((k) => s[`${k}_on`])) return { queued: 0, byKind: {} };
  if (!(await customersAllowed(businessId))) return { queued: 0, byKind: {} };

  const today = istDay(now);
  const due = []; // { kind, key, customer }
  if (s.birthday_on) {
    (await dateCandidates(businessId, 'birthday', today, s.birthday_days_before))
      .forEach((c) => due.push({ kind: 'birthday', key: `birthday:${c.year}`, c }));
  }
  if (s.anniversary_on) {
    (await dateCandidates(businessId, 'anniversary', today, s.birthday_days_before))
      .forEach((c) => due.push({ kind: 'anniversary', key: `anniversary:${c.year}`, c }));
  }
  if (s.yearly_on || s.miss_you_on) {
    for (const c of await visitCandidates(businessId, now)) {
      const d = visitDue(c.visits, now, s);
      if (d) due.push({ kind: d.kind, key: d.key, c });
    }
  }
  if (s.regular_on) {
    // Once a month per customer (the key), on top of the 30-day cap.
    const month = istDay(now).toISOString().slice(0, 7);
    (await regularCandidates(businessId, now, s.regular_min_visits))
      .forEach((c) => due.push({ kind: 'regular', key: `regular:${month}`, c }));
  }
  if (s.new_dish_on) {
    // One dish message per customer per week (on top of the 30-day cap).
    const week = new Set((await pool.request().input('b', sql.UniqueIdentifier, businessId).query(`
      SELECT customer_id FROM campaign_messages
      WHERE business_id = @b AND kind = 'new_dish' AND created_at >= DATEADD(day, -7, GETUTCDATE())`))
      .recordset.map((r) => String(r.customer_id).toLowerCase()));
    (await newDishCandidates(businessId, now, isRestaurant(s.business_type))).filter((c) => !week.has(String(c.id).toLowerCase()))
      .forEach((c) => due.push({ kind: 'new_dish', key: `dish:${c.itemId}`, c }));
  }
  if (!due.length) return { queued: 0, byKind: {} };
  due.sort((a, b) => KINDS.indexOf(a.kind) - KINDS.indexOf(b.kind));

  const recent = new Map((await pool.request().input('b', sql.UniqueIdentifier, businessId).query(`
    SELECT customer_id, COUNT(*) AS n FROM campaign_messages
    WHERE business_id = @b AND kind IS NOT NULL AND status IN ('queued', 'sent')
      AND created_at >= DATEADD(day, -30, GETUTCDATE()) GROUP BY customer_id`))
    .recordset.map((r) => [String(r.customer_id).toLowerCase(), r.n]));
  const info = (await pool.request().input('b', sql.UniqueIdentifier, businessId)
    .query('SELECT name FROM businesses WHERE id = @b')).recordset[0] || {};
  let remaining = await dailyRemaining(businessId);
  const tables = await favouriteTables(businessId, [...new Set(due
    .filter((d) => d.kind === 'birthday' || d.kind === 'anniversary').map((d) => d.c.id))]);
  const guests = []; // birthday guests newly invited: staff get a heads-up
  const bonusOn = (s.birthday_bonus > 0 || s.anniversary_bonus > 0 || s.regular_bonus > 0) && (await loyalty.getSettings(businessId)).enabled;

  const offers = require('./offers'); // lazily: offers.js needs this file's istDay
  const rows = [];
  const byKind = {};
  for (const { kind, key, c } of due) {
    if (remaining <= 0) break;
    const id = String(c.id).toLowerCase();
    if ((recent.get(id) || 0) >= s.max_per_30d) continue;
    const table = tables.get(id);
    const bonus = bonusOn ? (kind === 'birthday' ? s.birthday_bonus : kind === 'anniversary' ? s.anniversary_bonus : kind === 'regular' ? s.regular_bonus : 0) : 0;
    // A favourite-item wording needs an item; without one use the plain default.
    const tpl = kind === 'regular' && !c.item && s.templates.regular.includes('{item}')
      ? DEFAULT_TEMPLATES.regular : s.templates[kind];
    const offerValue = { birthday: s.birthday_offer, anniversary: s.anniversary_offer, regular: s.regular_offer }[kind] || 0;
    // Birthdays: valid for N days after the day itself. Others: N days from today.
    const expires = new Date((kind === 'birthday' || kind === 'anniversary' ? Date.UTC(c.year, c.m - 1, c.d) : today.getTime())
      + s.offer_valid_days * DAY);
    const offerText = offerValue ? offers.describe(s.offer_type, offerValue, s.offer_max) : '';
    let message = render(tpl, {
      name: (c.name || '').trim().split(/\s+/)[0] || 'there', shop: info.name, points: c.points,
      table, item: c.item, category: c.category, bonus, offer: offerText });
    if (offerValue && !tpl.includes('{offer}')) {
      message += ` Your special offer: ${offerText}, valid till ${ymd(expires)}. Just tell us your phone number when you pay.`;
    }
    if (bonus && !tpl.includes('{bonus}')) {
      message += ` We have added ${bonus} bonus points to your account — use them on your next bill.`;
    }
    if (table && (kind === 'birthday' || kind === 'anniversary') && !s.templates[kind].includes('{table}')) {
      message += ` We will keep table ${table} ready for you.`;
    }
    try {
      const ins = await pool.request()
        .input('b', sql.UniqueIdentifier, businessId)
        .input('cid', sql.UniqueIdentifier, c.id)
        .input('phone', sql.NVarChar(20), c.phone)
        .input('kind', sql.NVarChar(30), kind)
        .input('key', sql.NVarChar(100), key)
        .query(`INSERT INTO campaign_messages (business_id, customer_id, phone, status, kind, dedupe_key)
                OUTPUT INSERTED.id, INSERTED.phone VALUES (@b, @cid, @phone, 'queued', @kind, @key)`);
      // The dedupe row above succeeded, so this runs once per customer per year.
      if (offerValue) {
        await pool.request().input('b', sql.UniqueIdentifier, businessId).input('cid', sql.UniqueIdentifier, c.id)
          .input('kind', sql.NVarChar(30), kind).input('key', sql.NVarChar(100), key)
          .input('type', sql.NVarChar(10), s.offer_type).input('val', sql.Decimal(10, 2), offerValue)
          .input('max', sql.Decimal(10, 2), s.offer_max > 0 ? s.offer_max : null).input('exp', sql.Date, expires)
          .query(`INSERT INTO customer_offers (business_id, customer_id, kind, dedupe_key, type, value, max_amount, expires_at)
                  VALUES (@b, @cid, @kind, @key, @type, @val, @max, @exp)`);
      }
      if (bonus) {
        await pool.request().input('b', sql.UniqueIdentifier, businessId).input('cid', sql.UniqueIdentifier, c.id)
          .input('pts', sql.Int, bonus).input('note', sql.NVarChar(200), `${kind} bonus ${key}`)
          .query(`INSERT INTO loyalty_ledger (business_id, customer_id, kind, points, note)
                  VALUES (@b, @cid, 'adjust', @pts, @note)`);
      }
      rows.push({ ...ins.recordset[0], message });
      if (kind === 'birthday') guests.push(`${(c.name || c.phone).trim()}${table ? ` (table ${table})` : ''}`);
      recent.set(id, (recent.get(id) || 0) + 1);
      byKind[kind] = (byKind[kind] || 0) + 1;
      remaining--;
    } catch (err) {
      if (err.number !== 2601 && err.number !== 2627) throw err; // 26xx = already queued: fine
    }
  }
  if (guests.length) {
    require('./fcm').sendBirthdayNotification(pool, sql, businessId, guests)
      .catch((err) => logger.warn({ err }, 'birthday staff push failed'));
  }
  if (rows.length) {
    // Required here, not at the top: routes/customers pulls in express.
    const { sendQueued } = require('./routes/customers');
    setImmediate(() => sendQueued(rows, info.name || '', ''));
  }
  return { queued: rows.length, byKind };
}

/** Every business with an automation on. One failing business never stops the rest. */
async function runAll(now = new Date()) {
  await poolConnect;
  const ids = (await pool.request().query(`
    SELECT business_id FROM engagement_settings
    WHERE birthday_on = 1 OR anniversary_on = 1 OR miss_you_on = 1 OR yearly_on = 1 OR new_dish_on = 1 OR regular_on = 1`)).recordset;
  let queued = 0;
  for (const { business_id: id } of ids) {
    try {
      queued += (await runBusiness(id, now)).queued;
    } catch (err) {
      logger.error({ err, businessId: id }, 'engagement run failed for business');
    }
  }
  return { businesses: ids.length, queued };
}

/**
 * Runs runAll once per IST day, from 10:00, so a switched-on automation sends by
 * itself. Checked every 10 min; a restart after 10:00 just runs once more, which
 * is harmless (unique index on campaign_messages + the daily cap).
 * Production only, because dev points at a real DB with live WhatsApp:
 * ENGAGEMENT_SCHEDULER=on|off overrides.
 * shortcut: in-process timer, so every app instance runs it; safe via the dedupe,
 * but move to one cron/ENGAGEMENT_RUN_KEY caller if the load matters.
 */
function startScheduler() {
  const flag = process.env.ENGAGEMENT_SCHEDULER;
  if (flag ? flag !== 'on' : process.env.NODE_ENV !== 'production') return null;
  let lastDay = null;
  const tick = async () => {
    const now = new Date();
    const ist = new Date(now.getTime() + 330 * 60000);
    const day = ymd(ist);
    if (ist.getUTCHours() < 10 || day === lastDay) return;
    lastDay = day;
    try {
      logger.info(await runAll(now), 'engagement daily run');
    } catch (err) {
      lastDay = null; // try again on the next tick
      logger.error({ err }, 'engagement daily run failed');
    }
  };
  const t = setInterval(tick, 10 * 60 * 1000);
  t.unref();
  setTimeout(tick, 30 * 1000).unref();
  return t;
}

module.exports = {
  startScheduler, KINDS, DEFAULT_TEMPLATES, defaultsFor, recommendedFor, isRestaurant, render, istDay, median, visitDue, pickTable, getSettings, runBusiness, runAll,
};
