# Vittam Customer Engagement

# Part 1: What Is Built

**Status:** built in the working tree, **not committed or deployed yet** (all new files are untracked).
**Compared with:** Part 2 below. That plan was a 12-week design. What exists is a **smaller version** of it. Part 1B explains each rule in detail. Section 6 below lists the gaps.
**Written from:** reading the code and git status. Nothing here was run or tested by this document's author.

---

## 1. What an owner can do now

| Feature | Behaviour | Default |
|---|---|---|
| **Loyalty points** | Customers earn points on paid bills (default 200 points per ₹1,000, 1 point = ₹1). They can spend points as a bill discount. Owner can add or remove points by hand with a reason. | Off |
| **Customer profile** | Birthday, anniversary and notes per customer, plus points balance and history. | n/a |
| **Birthday / anniversary message** | WhatsApp message N days before (default 7), once a year. Optional bonus points and optional discount voucher. | Off |
| **Miss-you message** | When a customer is away much longer than their own usual gap (1.5× their median; 45 days if too few visits). One message per absence. | Off |
| **Yearly invite** | For customers who visit about once a year, invited 14 days before the expected visit. | Off |
| **Regular-customer thank-you** | For customers with N bills in 90 days (default 3). Optional bonus points and voucher. | Off |
| **New dish message** | Tells customers who like that category about a new item. | Off |
| **Points message** | WhatsApp "you earned N points, balance M" after a paid bill. Needs loyalty on. | Off |
| **Discount vouchers** | Birthday, anniversary and regular messages can create a one-time voucher (percent or flat, with validity days and an optional ₹ cap). Billing screen finds it by phone and applies it. A voided bill frees the voucher. | 0 (none) |
| **Campaign drafts** | Owner saves a named message for an audience (`all`, `regular`, `lapsed`). Audience count is shown. | n/a |
| **Caption writer** | AI writes 3 promo captions (English, Marathi, Hindi) to copy and post. Sends nothing. | Needs `ANTHROPIC_API_KEY` |
| **Birthday push to staff** | FCM push to owners listing guests with birthdays coming up. | n/a |

Every automation is opt-in per business. Opted-out customers are never messaged.

---

## 2. Safety rules in the code

- **No double sends.** A unique index on `(customer_id, kind, dedupe_key)` means "birthday:2027" can be queued once per customer, even if the daily job runs twice.
- **Caps.** At most `max_per_30d` automated messages per customer (default 4). The business's daily cap (500, trial 25) is shared with manual campaigns.
- **Points cannot count twice.** A unique index on `(bill_id, kind)` in the ledger makes a retried or offline-replayed bill earn only once.
- **Balance is never stored.** It is the sum of the ledger, so it cannot drift.
- **A redemption never fails a sale.** Points are clamped to the balance and to the owner's rules, then added to `discount_amount`, so GST, totals and reports need no special case.
- **Credit bills earn when paid**, not at sale.
- **Voided bills reverse** their points.
- **Time zone is IST.** Fixed, no per-business setting.

---

## 3. Backend

### 3.1 New files
| File | Purpose |
|---|---|
| `src/loyalty.js` | Settings, earn sweep, redeem (`planRedeem`, `recordRedeem`), balance, ledger, points message. |
| `src/engagement.js` | The daily job: settings, templates, birthday / anniversary / yearly / miss-you / regular / new dish, caps, queueing, scheduler. |
| `src/offers.js` | Voucher lookup (`findFor`) and `markUsed` when a bill carries `offer_id`. |
| `src/caption.js` | AI caption generator (text only). |
| `src/routes/loyalty.js` | Loyalty API. |
| `src/routes/engagement.js` | Engagement, campaigns and caption API, plus the internal run endpoint. |
| `src/routes/offers.js` | Voucher lookup API. |

### 3.2 Changed files
| File | Change |
|---|---|
| `src/server.js` | Mounts `/api/loyalty`, `/api/engagement`, `/api/offers`, `/internal/engagement`. Starts the scheduler. |
| `src/routes/bills.js` | Accepts `redeem_points`, `offer_id`, `customer_birthday`, `customer_anniversary`. Runs the loyalty sweep after create, finalize and update. |
| `src/customers.js` | `upsertCustomer` also stores birthday and anniversary. |
| `src/routes/customers.js` | List returns birthday, anniversary, notes and points. New `PUT /api/customers/:id`. |
| `src/whatsapp.js` | New `sendPointsMessage`. |
| `src/fcm.js` | New `sendBirthdayNotification`. |
| `src/middleware/rateLimiter.js` | New `captionLimiter` (20 per hour). |
| `tests/routes/bills.test.js` | Small update for the new behaviour. |

### 3.3 API
| Method and path | Who | Purpose |
|---|---|---|
| `GET/PUT /api/loyalty/settings` | read: any, write: owner | Earn and redeem rules |
| `GET /api/loyalty/lookup` | owner, cashier | Balance for a phone (billing) |
| `GET /api/loyalty/customers/:id` | owner | Points ledger |
| `POST /api/loyalty/customers/:id/adjust` | owner | Manual add or remove |
| `GET/PUT /api/engagement/settings` | owner | Switches and parameters |
| `GET /api/engagement/preview` | owner | Preview a message |
| `GET /api/engagement/activity` | owner | Last automatic messages |
| `POST /api/engagement/run` | owner (rate limited) | Run now |
| `POST /api/engagement/caption` | owner (rate limited) | AI captions |
| `GET /api/engagement/audience` | owner | Count for a group |
| `GET/POST/PUT/DELETE /api/engagement/campaigns` | owner | Campaign drafts |
| `GET /api/offers?phone=` | any | Usable vouchers for a phone |
| `PUT /api/customers/:id` | owner | Birthday, anniversary, notes |
| `POST /internal/engagement/run` | `ENGAGEMENT_RUN_KEY` bearer | External trigger |

### 3.4 Scheduler
`startScheduler()` in `engagement.js` runs the daily job once per IST day, from 10:00, checked every 10 minutes. **Production only**, unless `ENGAGEMENT_SCHEDULER=on|off` overrides. It is an in-process timer, so each app instance runs it. That is safe because of the dedupe index. Moving to one external caller of `/internal/engagement/run` is possible later.

---

## 4. Database migrations (087 to 094)

Each has a `_rollback.sql`. All DDL is idempotent.

| # | What it adds |
|---|---|
| 087 | `customers.birthday / anniversary / notes`, `loyalty_settings`, `loyalty_ledger` |
| 088 | `engagement_settings`, `engagement_templates`, `campaign_messages.kind` and `dedupe_key` with the unique index |
| 089 | `engagement_settings.new_dish_on` |
| 090 | `birthday_bonus`, `anniversary_bonus` points |
| 091 | `regular_on`, `regular_bonus`, `regular_min_visits` |
| 092 | `customer_offers` table and the offer columns on `engagement_settings` |
| 093 | `points_msg_on` |
| 094 | `campaigns` table (drafts) |

---

## 5. Frontend (Flutter)

| File | What |
|---|---|
| `lib/screens/engagement_screen.dart` (new) | `EngagementScreen` (automation switches and settings) and `CampaignsScreen` (drafts and dialog). |
| `lib/screens/loyalty_settings_screen.dart` (new) | Loyalty rules screen. |
| `lib/screens/customers_screen.dart` | Customer profile dialog: dates, notes, points ledger, manual adjust. |
| `lib/screens/home_screen.dart` | Voucher lookup by phone and apply, `offer_id` sent with the bill, birthday and anniversary values sent with the bill. |
| `lib/api.dart` | Loyalty, engagement, campaigns, offers and profile functions. `updateBillItems` accepts `customerBirthday` and `customerAnniversary`. |
| `lib/models/models.dart` | Customer fields for birthday, anniversary, notes, points. |
| `lib/l10n/*.arb` and generated files | English and Marathi strings. |

### Currently hidden (commented out)
These are written but switched off, so owners cannot reach them yet:

- **Campaigns entry in Settings** (`settings_screen.dart`, around line 561).
- **Birthday and Anniversary buttons on the billing customer dialog** (`home_screen.dart`, around line 3344).
- **Phone listener that loads vouchers** (`_onPhoneForOffers`, unused for now).
- **Loyalty settings button, points balance and profile edit in the Customers screen** (`customers_screen.dart`).

To turn a feature on, remove the `//` on those lines. Check each one after, because the hide was deliberate.

### Fixed during this work
`updateBillItems` in `api.dart` lacked the `customerBirthday` and `customerAnniversary` parameters that `home_screen.dart` already passed, which caused 4 compile errors. The parameters were added back. Only 2 unused-element warnings remain (`_dateButton`, `_onPhoneForOffers`), caused by the hidden UI above.

---

## 6. Gaps against the plan

| Plan item | Status |
|---|---|
| Consent field and `consent_log` (`marketing_consent`) | **Missing.** Only `opted_out` exists. This is the biggest risk: customers entered on a bill can be messaged without recorded consent. |
| Segments, saved rules | Missing. Audience is only `all`, `regular`, `lapsed`. |
| Message templates table with approval status | Partly. `engagement_templates` holds the owner's wording per automation. No approval tracking. |
| Campaign sending | **Not built.** Campaigns are saved as drafts only (migration 094 says "sending comes later"). |
| Delivery and read tracking, webhooks | Missing. |
| Workflow builder | Missing. |
| Analytics and reports | Missing. |
| Tiers (Silver, Gold, VIP), reward catalogue, referrals | Missing. |
| Points expiry | Missing. |
| Email and SMS | Missing. |
| `customer_metrics` cache | Missing. Insights are computed on demand. |
| Quiet hours, per-business send hour | Missing. The job sends from 10:00 IST. |
| Tick health check | Missing. |

---

## 7. Before this goes live

1. **`baseUrl` in `frontend/lib/api.dart`** points at a temporary `trycloudflare.com` tunnel. Switch it to `https://vittam.vengurlatech.com/api`.
2. **Commit all untracked files** (section 3.1, the migrations, the two new Flutter screens, the tests). Without them the server will not start with the new routes.
3. **Run migrations 087 to 094** on the server database.
4. **Environment variables:**
   - `WHATSAPP_TPL_POINTS` (points message template; without it the message is skipped).
   - `ENGAGEMENT_RUN_KEY` (internal run endpoint).
   - `ENGAGEMENT_SCHEDULER` (optional override).
   - `ANTHROPIC_API_KEY` and `CAPTION_MODEL` (caption writer).
   - `CAMPAIGN_DAILY_LIMIT`, `CAMPAIGN_TRIAL_DAILY_LIMIT` (optional).
5. **WhatsApp template.** Automatic messages go through the existing SMSala campaign template (free text, 2 variables). The Meta template for this was approved, but the provider and template id were still pending. Confirm before enabling any automation.
6. **Add consent** (section 6) before many businesses switch automations on. The shared WhatsApp number is at risk if customers report spam.
7. **Decide on the hidden UI** (section 5) and turn on what you want shipped.
8. **Test.** Run the backend tests (`loyalty`, `engagement` tests exist) and `flutter analyze`. Then place one test bill and run the daily job against your own phone number first.
9. **Do not commit** the generated `linux/macos/windows` plugin registrant files or `pubspec.lock` unless they are intended.


---

# Part 1B: How Each Part Works (Detail)

This section explains the rules in the code, so the owner, support and the next developer can predict what the system will do. It was written from reading `loyalty.js`, `engagement.js`, `offers.js` and the routes. It was not run.

---

## A. Loyalty points

### A.1 Settings (`loyalty_settings`, one row per business)
| Field | Default | Allowed range | Meaning |
|---|---|---|---|
| `enabled` | off | on/off | Master switch. Nothing earns or redeems while off. |
| `earn_points` | 200 | 1 to 100,000 (whole) | Points given per `earn_per_amount`. |
| `earn_per_amount` | 1000 | 1 to 10,000,000 | Rupees that earn `earn_points`. Default is 200 points per ₹1,000. |
| `point_value` | 1 | 0.01 to 100,000 | Rupees one point is worth. |
| `min_redeem_points` | 0 | 0 to 1,000,000 | Smallest redemption allowed. |
| `max_redeem_pct` | 100 | 1 to 100 | Highest share of the bill points may pay for. |
| `enabled_at` | set when turned on | n/a | Only bills after this time earn. It restarts each time loyalty is switched from off to on, so old bills never back-earn. |

Anyone signed in can read the settings (billing needs them). Only the owner can change them.

### A.2 Earning
- Points are `floor((subtotal - discount_amount) × earn_points ÷ earn_per_amount)`.
- The base is the **pre-tax amount after discounts**. Tax and extra charges do not earn.
- Because a redemption is stored as part of `discount_amount`, **points that were spent do not earn again**.
- A bill earns only if it is **finalized**, **paid** (credit bills earn when paid) and **has a customer phone**. Walk-ins with no phone earn nothing.
- Earning is done by a **sweep**, not by a hook in each route. `sweep(businessId)` runs after create, finalize and update of a bill, and also when the balance is looked up. One idempotent sweep covers every way a bill can be finalized.
- The sweep looks back at most **60 days** (and never before `enabled_at`), so it never scans a whole history.
- If the customer row does not exist yet, the bill is picked up by the next sweep.
- `NOT EXISTS (earn row for this bill)` plus the unique `(bill_id, kind)` index mean a bill earns **once**, even with retries or offline replay.

### A.3 Redeeming
- The cashier asks the app for the balance (`GET /api/loyalty/lookup?phone=`). It returns `enabled`, `points`, `point_value`, `min_redeem_points`, `max_redeem_pct`.
- The bill is sent with `redeem_points`. Inside the same database transaction:
  1. The customer's ledger is read with `UPDLOCK, HOLDLOCK`, so two devices cannot spend the same points.
  2. The request is clamped to the **smallest** of: the balance, the room left on the bill, `max_redeem_pct` of the subtotal (divided by `point_value`).
  3. If the result is below `min_redeem_points`, it becomes 0.
  4. The rupee value is added to `discount_amount`. A `redeem` row (negative points) is written.
- The sale is **never rejected** because of points. If the clamp gives 0, the bill goes through without a redemption.
- The response carries `loyalty_redeemed_points` when points were used, so the app can show what was really applied.
- Only finalized bills redeem. Draft bills do not.

### A.4 Void
A voided bill gets a `void_earn` (and `void_redeem`) row that reverses its points. The sweep creates these. If the customer has already spent the earned points the balance can go negative; later earnings offset it.

### A.5 Ledger
- `loyalty_ledger` is append-only. Kinds: `earn`, `redeem`, `void_earn`, `void_redeem`, `adjust`.
- Balance = `SUM(points)`. It is never stored.
- Owner screens show the latest 50 rows and the balance.

### A.6 Manual adjust
`POST /api/loyalty/customers/:id/adjust { points, note }`. Owner only. `points` is a non-zero whole number up to 1,000,000 either way. A `note` is required (max 200 characters). Bonus points from automations also use the kind `adjust`, with a note such as `birthday bonus birthday:2027`.

### A.7 "Points earned" WhatsApp message
- Sent by `notifyEarned` after a sweep, for the bills that sweep just credited.
- Needs all of: loyalty on, the owner's `points_msg_on` switch, the env var `WHATSAPP_TPL_POINTS`, customer not opted out.
- Only bills finalized in the last 24 hours (so enabling it does not message old bills).
- Message: shop name, points earned, balance. Sent through `sendPointsMessage`. Result is saved as `sent`, `skipped` or `failed` in `campaign_messages`.
- A row with kind `points` and the bill id as dedupe key prevents a second message for the same bill.

---

## B. Daily automations

### B.1 The kinds and their order
Priority order when the daily cap is short: `birthday`, `anniversary`, `yearly`, `miss_you`, `regular`, `new_dish`.

| Kind | Who gets it | Dedupe key | Extra limits |
|---|---|---|---|
| `birthday` | Birthday falls within the next N days (default 7). A window, so a missed day costs nothing. | `birthday:<year of that birthday>` | Once a year |
| `anniversary` | Same rule on the anniversary date. | `anniversary:<year>` | Once a year |
| `yearly` | Customers whose median gap between visits is **300 to 420 days**. Invited from `yearly_days_before` (default 14) days before the expected visit until 30 days after it. | `yearly:<year of expected date>` | Skipped for "miss you" so a yearly visitor is not "missed" after a few months |
| `miss_you` | Away longer than their threshold, up to 365 days. Threshold: with **2 or more gaps**, `max(21, 1.5 × median gap)` days. With fewer, `miss_you_fallback_days` (default 45). | `miss:<date of last visit>` | One per absence; a new visit starts a new key |
| `regular` | At least `regular_min_visits` (default 3) finalized bills in the last 90 days. | `regular:<year-month>` | Once a month |
| `new_dish` | See B.3. | `dish:<item id>` | Once a week per customer |

Common rules for all kinds:
- Customers with `opted_out = 1` are skipped.
- The business must have the customers feature allowed (`customersAllowed`).
- Birthdays and anniversaries are matched by month and day.
- "Today" is the **Indian calendar day (IST)**.
- Visit history uses the last 12 finalized bills in the last 800 days.

### B.2 Guards in every run
1. **30-day cap.** A customer gets at most `max_per_30d` (default 4, range 1 to 30) automated messages in 30 days.
2. **Daily cap.** 500 per business per day (25 for trials), shared with manual campaigns. Both can be changed with env vars.
3. **Dedupe.** A unique index on `(customer_id, kind, dedupe_key)` means a second run cannot queue the same message. A duplicate-key error is treated as "already queued", not as a failure.
4. **Kill switch per automation.** Every automation is off by default.
5. **Failure isolation.** If one business throws, the others still run.

### B.3 New dish
- Looks at items **created in the last 7 days**, active, with a category.
- **Restaurants:** every customer who had a finalized bill in the last 180 days gets the message about the newest dish.
- **Shops (retail):** only customers whose **most-bought category in the last 180 days** matches the new item's category.
- **Size match (clothes, shoes):** if the new item has active sizes in stock, the customer is messaged only if they usually buy one of those sizes. A size is "usual" after **2 or more** purchases in that category. A customer with no size history is not filtered.

### B.4 Regular customers
Finds customers with enough visits, plus the item they bought most in the last 180 days. For restaurants the wording uses `{item}` (the favourite). If there is no favourite, the plain default wording is used instead.

### B.5 Birthday and anniversary extras
- **Favourite table (restaurants).** The table is chosen when the customer has **3 or more** visits to it and at least **half** of their table visits (`pickTable`). The message adds "We will keep table N ready for you." (or fills `{table}` in the owner's own wording).
- **Bonus points.** `birthday_bonus`, `anniversary_bonus`, `regular_bonus` (0 to 5,000). Only given when loyalty is on. Written to the ledger at the same time as the message, so once per customer per key. If the wording has no `{bonus}`, a sentence is appended.
- **Voucher.** See section C.
- **Staff push.** New birthday invitations send an FCM notification to the business's owners: names (up to 5, then "+N more"), with the table in brackets when known.

### B.6 Message wording
- Placeholders: `{name}`, `{shop}`, `{points}`, `{table}`, `{item}`, `{category}`, `{bonus}`, `{offer}`. `{name}` is the **first name** only, or "there" when missing.
- Default wording exists in code per kind, with separate **retail** and **restaurant** versions for birthday, anniversary, regular and new dish.
- The owner can replace the wording per kind (up to 400 characters). An empty text puts back the default.
- `recommended` (returned by the settings API) suggests which automations to switch on, by business type. For example restaurants: all on, with bonuses 100 / 100 / 50. Retail: new dish off, bonuses 50 / 50 / 0. The owner must still press Save. Nothing is sent until then.
- `GET /api/engagement/preview?kind=&customer_id=` shows the message without sending (a sample "Asha Patil" with 120 points when no customer is given).

### B.7 Sending
Messages are inserted into `campaign_messages` as `queued`, then handed to the existing `sendQueued` in `routes/customers.js` (the same path manual campaigns use), through `setImmediate`. It uses the SMSala campaign template (free text, 2 variables).

### B.8 Scheduler
- Runs `runAll` once per IST day, from **10:00**. Checked every 10 minutes. The first check is 30 seconds after the server starts.
- **Production only.** `ENGAGEMENT_SCHEDULER=on` or `off` overrides.
- It runs for every business with at least one automation on.
- A restart after 10:00 runs it once more. This is harmless because of the dedupe index and the caps.
- If the run fails, it retries on the next check.
- Alternative: an external caller of `POST /internal/engagement/run` with `ENGAGEMENT_RUN_KEY` as a bearer token. The endpoint is off while the key is unset.
- Owners can also press "Run now" (`POST /api/engagement/run`, limited by the WhatsApp rate limiter). It is safe to repeat.

### B.9 Settings ranges (validated by the server)
| Setting | Range |
|---|---|
| `birthday_days_before` (also used for anniversaries) | 1 to 30 |
| `miss_you_fallback_days` | 14 to 365 |
| `yearly_days_before` | 1 to 60 |
| `max_per_30d` | 1 to 30 |
| `birthday_bonus`, `anniversary_bonus`, `regular_bonus` | 0 to 5,000 |
| `regular_min_visits` | 2 to 30 |
| `birthday_offer`, `anniversary_offer`, `regular_offer` | 0 to 100,000 |
| `offer_valid_days` | 1 to 60 |
| `offer_max` | 0 to 100,000 |
| `offer_type` | `percent` or `flat` |
| A percent offer | cannot be more than 100 |

---

## C. Discount vouchers

1. **Created by the daily job**, in the same step as the message, for birthday, anniversary and regular, when that occasion's offer value is above 0. One voucher per customer per occasion per year, guarded by the unique index on `(customer_id, kind, dedupe_key)`.
2. **Type:** `percent` or `flat` (one type per business). Optional cap in rupees for percent offers (`offer_max`, 0 = no cap).
3. **Validity:** for birthday and anniversary, `offer_valid_days` **after the day itself**. For regular, from today.
4. **Message text:** if the owner's wording has no `{offer}`, a sentence is added: "Your special offer: 10% off (up to ₹200), valid till YYYY-MM-DD. Just tell us your phone number when you pay."
5. **At billing:** `GET /api/offers?phone=` returns vouchers the number can use today (not expired, not already used). The app applies the first one and sends `offer_id` with the bill.
6. **Marking used:** when a finalized bill carries `offer_id`, the voucher is stamped with the bill (`used_bill_id`). It never rejects a sale. A bad, used or expired voucher is simply not applied.
7. **Void frees it.** A voucher whose bill was voided counts as usable again (checked when read; nothing needs undoing).
8. **The server does not recompute the discount.** The cashier can already type any discount, so the voucher only protects against reuse.

---

## D. Customer profile

- New columns on `customers`: `birthday`, `anniversary`, `notes` (up to 500 characters).
- `PUT /api/customers/:id { birthday, anniversary, notes }`: each field optional, null or empty clears it. Dates are `YYYY-MM-DD`. The app sends year **2000** when the year is unknown.
- Bills also carry `customer_birthday` and `customer_anniversary`. `upsertCustomer` stores them when valid and never overwrites a stored date with a blank (`COALESCE`).
- The customer list API now returns `birthday`, `anniversary`, `notes` and `points`.

---

## E. Campaign drafts

- `POST/GET/PUT/DELETE /api/engagement/campaigns`. Owner only.
- Fields: `name` (1 to 100), `message` (1 to 500), `audience` (`all`, `regular`, `lapsed`). Status starts as `draft`.
- Only a **draft** can be edited or deleted.
- The list returns the 50 newest, each with a live `count`, and the shop name for the preview ("Message from <shop>: ...").
- **Audience groups** (all exclude opted-out customers and require at least one finalized bill):
  - `all`: everyone.
  - `regular`: 3 or more finalized bills in the last 90 days.
  - `lapsed`: had a bill, but none in the last 60 days.
- **There is no send action.** Migration 094 says "sending comes later".

---

## F. Caption writer

- `POST /api/engagement/caption { idea, language }`. Owner only. Limit: 20 per hour.
- `idea` 3 to 300 characters. `language`: `en`, `mr` or `hi`.
- Returns 3 captions, each under 300 characters. Rules in the prompt: use only the owner's offer, dates and prices, no hashtags, at most 2 to 3 emojis, shop name at most once.
- Answers 503 "not set up" when no API key or model is configured, and 502 on AI failure.
- **Nothing is sent to anyone.** The owner copies a caption.

---

## G. Access and permissions

| Area | Who |
|---|---|
| Engagement and campaign routes | **Owner only**, and the business must have the customers feature (`customers_disabled` otherwise) |
| Loyalty settings write, ledger, adjust | Owner |
| Loyalty settings read, lookup | Any signed-in user, for billing |
| Offers lookup | Any signed-in user, for billing |
| `PUT /api/customers/:id` | Owner (customers routes are owner-only) |

All queries filter by `business_id` from the login token. A customer or campaign id from another business returns 404.

---

## H. Known issues and things to check

1. **Likely bug, manual points adjust.** In `routes/loyalty.js` the adjust insert reads `SELECT id, id, 'adjust', ...`, which puts the **customer id into the `business_id` column**. The balance still changes (it sums by customer), but queries that also filter by `business_id` (the ledger list, the engagement bonus count) can miss these rows, and the row belongs to no business. It should select `@business_id` first. Verify in the database and fix before releasing.
2. **No consent record.** Marketing goes to anyone with a phone who has not opted out.
3. **Campaigns cannot be sent.** Drafts only.
4. **One timezone.** IST only. There is no per-business send hour or quiet hours.
5. **Points message needs a template.** Without `WHATSAPP_TPL_POINTS` it is skipped silently as `skipped`.
6. **Scheduler runs in every instance.** Safe because of the dedupe index, but wasteful with more than one server.
7. **Hidden UI.** See Part 1, section 5.
8. **Nothing here has been run.** Run the existing tests (`tests/unit/loyalty.test.js`, `tests/unit/engagement.test.js`, `tests/routes/loyalty.test.js`, `tests/routes/engagement.test.js`, and the updated `tests/routes/bills.test.js`), then a manual test with your own phone number.

---

# Part 2: Original Implementation Plan

The plan this work started from. Part 1 above shows what was actually built.

---

# Vittam Customer Engagement, Loyalty, Retention & Campaign System: Implementation Plan

**Status:** PLAN ONLY. No source code has been changed. This file is the only thing created.
**Date:** 2026-12-17 · **Basis:** inspection of `backend/` (Express 5 + MSSQL), `frontend/` (Flutter) and `.github/`, at commit `ec82db57`.
**Supersedes:** the untracked draft `docs/CUSTOMER_ENGAGEMENT_PLAN.md`. That draft is a good start but is wrong on two facts (see §2.6) and lacks campaigns, workflows, analytics, email/SMS and the testing and risk detail requested here.

Anything marked **[verify]** is something I could not confirm from the repository and that needs a human answer before it is built.

---

## 1. Executive Summary

Vittam is a Flutter billing app (Android, iOS, Windows, macOS, web) with a Node/Express/SQL Server backend, sold to small Indian retail shops and restaurants. It already captures a customer's phone and name on every bill, keeps a `customers` table with opt-out, and can send one free-text WhatsApp campaign to a hand-picked list with a daily cap. That is about 10% of what is asked for.

**What is missing:** loyalty points, birthdays and anniversaries, any scheduler, templates, segments, scheduled or automated sends, delivery tracking, consent records, analytics, email and SMS channels, a customer profile screen, and any reservation or booking concept.

**Approach.** Build on what exists instead of beside it:

1. Keep `customers` as the single customer record. Extend it, do not replace it.
2. Keep bills as the source of truth for visits, spend, favourite items and favourite table. Compute it, with a rebuildable nightly cache for set-based scans.
3. Add an append-only **loyalty ledger**. Balance is the sum of the ledger.
4. Extend `campaign_messages` into the single message log for manual campaigns and automations alike, so the daily cap, retries and reporting stay in one place.
5. Add one **scheduler tick** (external trigger, secret-protected, idempotent) that drives scheduled campaigns and automations. Nothing like it exists today.
6. Extend `customers_screen.dart` and the Settings entry point in Flutter, using the same patterns. Do not create a parallel module.

**Delivery in 5 phases.** MVP is phases 1 to 3 (points that work at billing, a customer profile, templates, segments, scheduled campaigns and four core automations with caps and consent). Phases 4 and 5 add the workflow builder, email and SMS, analytics depth, referrals and AI drafting.

**Four decisions block the start** (full list in §15.3): points economics, consent policy, scheduler host, and whether this is restaurant-only for table features.

---

## 2. Existing Project Analysis

### 2.1 Architecture (verified)

| Layer | Technology | Evidence |
|---|---|---|
| Backend | Node, **Express 5**, `mssql` (SQL Server), `jsonwebtoken`, `pino`, `ws`, `firebase-admin`, `@anthropic-ai/sdk`, `express-rate-limit` | [backend/package.json](../backend/package.json) |
| DB | SQL Server. Plain-SQL migrations `NNN_name.sql` with `_rollback.sql` twins, run by `src/migrate.js`. Last is **086**. Idempotent DDL (`IF OBJECT_ID(...) IS NULL`). Numbers 044 and 045 are unused. | `backend/src/migrations/` |
| Hosting | IIS + iisnode (`web.config`). Env via `.env`. GitHub Actions CI. Play Store deploy script. | `backend/web.config`, `.github/workflows/`, `deploy/` |
| Frontend | **Flutter** (Dart ≥3.5), `flutter_riverpod`, `http`, `sqflite` (offline queue), `fl_chart`, `firebase_messaging`, `web_socket_channel`, `pdf`/`printing`. Strings in `l10n/app_en.arb` and `app_mr.arb` (English, Marathi). | [frontend/pubspec.yaml](../frontend/pubspec.yaml) |
| Marketing site | React (Vite) in `landingPage/`. Not an operations dashboard. | `landingPage/src` |
| Admin | Server-rendered/admin routes at `/admin` ([admin.js](../backend/src/routes/admin.js)) for Vittam staff, plus `/internal/billing` with its own bearer key. | `server.js:329-333` |
| Real time | `ws` server ([realtime.js](../backend/src/realtime.js)) broadcasting `stock`, kitchen, tables, drafts. | `server.js:401` |
| Tests | Jest + supertest; `tests/routes/*` (40 files, DB mocked) and `tests/unit/*` (22). Coverage thresholds are low (25% lines). Flutter tests in `frontend/test`. | `package.json`, `tests/` |

"Vittam dashboard" in this plan means the **Flutter app's owner screens** (the same app on phone, tablet and desktop). There is no separate web back-office to extend. If a web console is wanted, that is a new project (§16).

### 2.2 Conventions to follow (verified)

- **Routes:** one file per area in `src/routes/`, mounted in `server.js` under `/api/<area>`. Guards are `requireAuth`, then role middleware, then (for customers) `customersEnabled`.
- **Owner-only:** `ownerOnly` in [routes/customers.js](../backend/src/routes/customers.js) checks `req.user.role === 'owner'`. Staff roles are `cashier`, `server`, `kitchen` ([staff.js](../backend/src/routes/staff.js)).
- **SQL:** parameterised `pool.request().input(...)` only. Sort columns come from fixed maps. UUIDs are validated with `UUID_RE`. Multi-statement batches cut round trips (the hosted DB costs about 90 ms a trip).
- **Tenancy:** every row has `business_id`, and every query filters on `req.user.business_id` from the JWT. There is no row-level security.
- **Never fail a sale because of a side effect:** `upsertCustomer` runs after commit, is not awaited and swallows errors. Anything I add to the billing path must follow this, with one deliberate exception (redemption, §8.2).
- **Audit:** `audit.js` is an append-only writer, never throws, with `event_type` values constrained by a CHECK constraint (new event types need a migration).
- **Entitlements:** `subscriptions.allow_customers` (migration 048), cached 60 s, cleared by the admin save.
- **Frontend:** API calls are top-level functions in [api.dart](../frontend/lib/api.dart) (1,654 lines). Screens are large stateful widgets. Riverpod providers exist for bills, items, credit and so on, but `customers_screen.dart` uses injected loader functions. Features are gated on `session.customersEnabled`.

### 2.3 What exists and can be reused

| Capability | Where | How it will be reused |
|---|---|---|
| Customer record: `business_id + phone` (10-digit canonical), name, address, GSTIN, `opted_out`, `opted_out_at` | migrations 046, 047, 061 · [customers.js](../backend/src/customers.js) | Extended with profile fields. Remains the one customer table. |
| One person across phone formats | `canonicalPhone`, `billPhoneMatch`, SQL `dbo.canonical_phone` | Reused for every join to bills. |
| Auto-capture from bills, online orders and QR orders | `upsertCustomer` called from `bills.js:1258, 2594, 2905`, `online_orders.js:256`, `public_order.js:522` | Capture points for consent and birthday prompts. |
| Computed visits, spend, last visit (never stored) | `AGG_INTO_TEMP` in [routes/customers.js](../backend/src/routes/customers.js) | Basis of segments. Rule kept. |
| List filters: spend, visits, recency, opt-out; "select all" ids (cap 500) | same file | Seed for the segment builder. |
| Bulk WhatsApp send with queue rows | `POST /api/customers/message`, `sendQueued`, `campaign_messages` | Becomes the delivery path for campaigns and automations. |
| Per-business daily cap (500; trial 25; env `CAMPAIGN_DAILY_LIMIT`, `CAMPAIGN_TRIAL_DAILY_LIMIT`) | same file | Shared cap across manual and automated sends. |
| Customer-facing bill history, statements | `GET /:id/bills`, `customer_statement_screen.dart`, `credit.js` | Profile "Visits" tab. |
| Meta Cloud API sender with named-parameter templates | `metaSend`, `namedBody` in [whatsapp.js](../backend/src/whatsapp.js) | Preferred channel for per-type templates (§12.1). |
| Push to staff | [fcm.js](../backend/src/fcm.js), `user_notify_prefs` (067) | Staff alerts (birthday guest tonight). |
| Audit trail | [audit.js](../backend/src/audit.js) | Points adjustments, campaign sends, consent changes. |
| Rate limiting | `whatsappLimiter` (300/h per user) | Applied to every new send endpoint. |
| Entitlement flag | `customersAllowed` | Gates all new endpoints. |
| Charts | `fl_chart` | Analytics screens. |
| Claude SDK | `@anthropic-ai/sdk`, used by `purchaseScan.js`, with its own monthly allowance (`purchase_scan_limit`) | Pattern for optional AI drafting (§16). |
| Items with `major_category`, `category` | `items` (free text, no categories table) | "Favourite food/drink" families. |
| Tables | `tables`, `bills.table_id` | Favourite table (restaurant only). |
| Credit ledger | `credit.js`, `payment_status`, migration 022/051 | Points are not earned on unpaid credit. |

### 2.4 Orders, bills and "bookings"

- **Bills** (`bills`) are the sale. Status `draft | finalized | voided`. `payment_status` is paid or credit. A void is `DELETE /api/bills/:id`, which sets `status='voided'`. Sales returns exist (migration 082).
- **Orders**: online store and QR table orders (`online_orders`, `public_order.js`, `public_store.js`) become bills when accepted.
- **Bookings / reservations: do not exist.** There is no booking table, route or screen. A "reserve my favourite table" feature is therefore new work (§16), and phase 1 to 3 messages can only *invite* a customer to call or visit.
- **Several paths finalize a bill:** `POST /api/bills` with `status:'finalized'` (including the offline queue), `PUT /:id/finalize`, `finalizeWithTenders` (split payments and credit collection), online-order accept, and QR order settle. Points earning has to be correct on all of them (§8.1).

### 2.5 Technical limitations and dependencies

1. **No scheduler.** `server.js` has no timer or cron. Only `realtime.js` uses `setInterval` (a WebSocket heartbeat). iisnode recycles idle processes, so in-process timers are unreliable on this host.
2. **Two WhatsApp providers.** Per the header of `whatsapp.js`: bill links, OTPs and admin alerts go through **Meta's WhatsApp Cloud API** (`WA_PHONE_NUMBER_ID`, `WA_TOKEN`). **Customer campaigns still go through SMSala** (`api2.smsala.com`) using one template (`WHATSAPP_TPL_CAMPAIGN`) with two variables (shop name, message), "until a Meta template exists for them".
3. **Single shared sender.** Every business sends from Vittam's one number. A spam report or a quality drop on that number hurts all customers of Vittam. This is the main risk of the whole project.
4. **No delivery receipts.** `campaign_messages.status` records what the provider API returned at send time (`sent`, `failed`, `skipped`). There is no delivered or read status, no reply capture, and no inbound webhook endpoint for either provider.
5. **No email or SMS integration.** No mail library in `package.json`. SMSala is an SMS/WhatsApp gateway, so it may also send SMS **[verify]**.
6. **No timezone setting.** All timestamps are `GETUTCDATE()`. `businesses.state` is the only locale field. The product is India-only (₹, GST, `+91`). Schedules will use IST (UTC+05:30) **[verify no non-India businesses]**.
7. **Bills are heavy to scan.** The list endpoint computes aggregates per customer with a `CROSS APPLY` over bills, using the `(business_id, customer_phone)` index (migration 022). Fine for one screen, too slow for a nightly scan across all businesses.
8. **Offline billing.** The Flutter app queues bills (`client_bill_id`) and replays them later, so earn and redeem must be idempotent and tolerate stale balances.
9. **Customers can be created without consent.** Any phone typed on a bill becomes a messageable customer. Only `opted_out` exists.
10. **Single-instance assumption** **[verify]**. Multiple iisnode instances or scale-out would need the locking in §7.4.

### 2.6 Corrections to the earlier draft (`CUSTOMER_ENGAGEMENT_PLAN.md`)

| Draft said | Reality | Effect |
|---|---|---|
| Campaigns use "one approved Meta WhatsApp template" | Campaigns go via **SMSala**. Meta is used for bill/OTP/alerts. | Per-type Meta templates need new approval; reusing the existing template means free text only. |
| "Nothing new needs Meta approval" | True only if automations reuse the SMSala campaign template, which allows no structure beyond one free-text variable. | Personalised, structured messages (offer, points) realistically need new templates (§12.1). |
| Table reservations out of scope until phase 4 | Confirmed, and there is no booking module at all. | Same. |

---

## 3. Functional Requirements

Numbering is used by the traceability table in §17.1. **MVP** = phases 1 to 3. **Adv** = phases 4 to 5.

### A. Customer 360° Profile
- FR-A1 View identity, contact, GSTIN, address, notes, created date. **MVP**
- FR-A2 Edit birthday, anniversary, notes, preferred table, preferences/tags. **MVP**
- FR-A3 Visit and purchase history with line items (exists: `GET /:id/bills`). **MVP**
- FR-A4 Computed insights: visits, lifetime spend, average bill, last visit, visit gap, favourite items, favourite drinks, favourite table, preferred payment mode, preferred days and times. **MVP**
- FR-A5 Segment tag and loyalty tier. **MVP**
- FR-A6 Loyalty balance and ledger; message history; consent state. **MVP**
- FR-A7 Feedback and ratings captured and shown. **Adv** (nothing captures feedback today)
- FR-A8 Timeline of events (bill, message, points, consent change). **Adv**

### B. Loyalty & Rewards
- FR-B1 Business-level earn rule, e.g. 200 points per ₹1,000 (configurable ratio, base and rounding). **MVP**
- FR-B2 Redeem points as a bill discount, with minimum and maximum share of the bill. **MVP**
- FR-B3 Append-only ledger with reasons, and manual adjust with a required note (audited). **MVP**
- FR-B4 Void and return reverse earned and redeemed points. **MVP**
- FR-B5 Points expiry with reminder messages. **MVP** (expiry), reminder via automation
- FR-B6 VIP tiers with thresholds, earn multipliers and perks. **MVP**
- FR-B7 Reward catalogue (free item, % off, fixed off) redeemable for points. **Adv** (phase 4)
- FR-B8 Referral rewards for referrer and referee. **Adv** (phase 5)
- FR-B9 Balance shown at billing, on the receipt and in the WhatsApp bill message. **MVP**

### C. Smart Engagement (event-led messages)
Birthday, anniversary, first visit and welcome, repeat-visit thanks, favourite item back in stock or new menu item, invitation for a favourite table, inactive re-engagement, yearly visit reminder, personalised offers. See workflows in §10. MVP covers birthday, anniversary, welcome/second-visit, inactive, points expiry. The rest are **Adv**.

### D. Retention Automation
- FR-D1 Lapsed detection at 30, 60, 90 days, and per-customer cadence-based detection. **MVP**
- FR-D2 Regular and VIP identification. **MVP**
- FR-D3 Likely-to-return score (rule-based). **Adv**
- FR-D4 Customer journeys: multi-step workflows with waits and conditions. **Adv**
- FR-D5 Frequency caps, quiet hours, and priority between messages so customers are not spammed. **MVP**

### E. Campaign Management
- FR-E1 Create, edit, duplicate, pause, cancel, archive campaigns. **MVP**
- FR-E2 Audience by saved segment, ad-hoc filters, or hand-picked customers. **MVP**
- FR-E3 Run now, schedule once, recurring. **MVP** (now, once), **Adv** (recurring)
- FR-E4 Channels: WhatsApp **MVP**; SMS and email **Adv**.
- FR-E5 Message templates with placeholders and a live preview. **MVP**
- FR-E6 Test send to the owner's own number. **MVP**
- FR-E7 Per-campaign report: audience, queued, sent, delivered, failed, replied, converted, revenue. **MVP** (sent/failed/converted), **Adv** (delivered/read/replied, which need provider webhooks)
- FR-E8 Cost estimate before sending and a hard confirm over a size threshold. **MVP**

### F. Analytics
Retention rate, repeat-visit rate, customer lifetime value, new vs returning, loyalty liability (points outstanding), points earned/redeemed/expired, campaign conversion and attributed revenue, engagement reports. **MVP**: dashboard KPIs, loyalty and campaign summaries. **Adv**: cohort retention, CLV by segment, exports.

### G. Cross-cutting
- FR-G1 Consent capture, record and enforcement. **MVP**
- FR-G2 Roles: owner full, cashier limited (§12.4). **MVP**
- FR-G3 Audit of loyalty adjustments, settings changes and campaign sends. **MVP**
- FR-G4 Admin kill switch per business (existing `allow_customers`) plus new flags. **MVP**
- FR-G5 English and Marathi strings for every screen. **MVP**
- FR-G6 Works for retail and restaurants. Table features hide for retail. **MVP**

---

## 4. Feature Breakdown

### 4.1 Customer 360° data sources

| Item | Source | Stored or computed |
|---|---|---|
| Name, phone, address, GSTIN | `customers` | stored |
| Birthday, anniversary, notes, preferred table | `customers` (new columns) | stored |
| Visits, lifetime spend, average bill, last/first visit | `bills` (`status='finalized'`) | computed; cached in `customer_metrics` for scans |
| Favourite food / drink | `bill_items` joined to `items.category` / `major_category` | computed, top N by quantity with recency weighting |
| Favourite table, seating | mode of `bills.table_id` joined to `tables.table_number` | computed; owner override column |
| Visit frequency, expected next visit | median gap between finalized bill dates (≥3 visits) | computed |
| Spending behaviour | average bill, spend trend vs previous 90 days, payment-mode mix | computed |
| Preferences, feedback | tags (`customer_tags`), notes, feedback rows | stored |
| Loyalty balance, tier | `loyalty_ledger`, tier thresholds | balance computed; tier cached in `customer_metrics` |
| Opt-out, consent | `customers`, `consent_log` | stored |

"Drinks" are not a separate concept in the schema. Drinks are identified by category name or a business-level mapping (`engagement_settings.drink_categories`). **[verify with real menus]**

### 4.2 Loyalty rules

- **Earn:** `points = floor(base / earn_per_amount) * earn_points * tier_multiplier`. Default 200 per ₹1,000 means 0.2 points per ₹1. `base` is a business setting: paid amount excluding tax and charges (recommended), pre-tax subtotal, or grand total.
- **Redeem:** `₹ value = points × point_value` (default ₹1). Limits: `min_redeem_points`, `max_redeem_pct` of the bill.
- **Expiry:** optional `expiry_days`, FIFO consumption, a nightly job writes `expire` rows.
- **Tiers:** Regular, Silver, Gold, VIP (names editable). Entry rule on rolling-12-month spend and visit count, with a multiplier and perk text.
- **Money safety:** at ₹1 per point, 200 points per ₹1,000 is a 20% rebate. The owner must see the effective rebate on the settings screen and get a warning above a threshold.

### 4.3 Segments

System segments (computed): `new` (1 visit), `repeat`, `regular`, `vip`, `at_risk`, `lapsed_30/60/90`, `birthday_soon`, `anniversary_soon`, `high_spender`, `has_points`, `points_expiring`, `never_redeemed`, `opted_in`. Custom segments are saved rule trees (AND/OR of fields: spend, visits, recency, tier, tags, favourite item/category, table, birthday month, points, consent). Rules are stored as JSON and compiled to parameterised SQL by a whitelist compiler (§6.2).

### 4.4 Message templates

Per business and per kind. Placeholders: `{name}`, `{shop}`, `{points}`, `{tier}`, `{fav_item}`, `{fav_table}`, `{offer}`, `{expiry_date}`, `{last_visit}`. Defaults ship in code (English and Marathi), so a business works with no setup. A renderer validates unknown placeholders and the length limit (existing `MAX_MESSAGE = 500`). Output goes through `campaignText` / `waText` to satisfy provider rules (no newlines, tabs, or commas for SMSala).

---

## 5. Database Design

All DDL is idempotent, numbered from **087**, and each has a `_rollback.sql`. Every table has `business_id UNIQUEIDENTIFIER NOT NULL` and an index leading with it. FKs to `businesses` and `customers` are **declared** on new tables. This differs from `customers`, which has none, but migration 001 adds FKs elsewhere. Where a customer can be deleted, children are `ON DELETE CASCADE` for derived data and `NO ACTION` for ledgers.

### 5.1 Reused tables

| Table | Change |
|---|---|
| `customers` | Add columns (087). No other change. |
| `campaign_messages` | Add `kind`, `campaign_id`, `automation_id`, `dedupe_key`, `channel`, `template_id`, `body`, `scheduled_for`, `sent_at`, `delivered_at`, `read_at`, `attempts`, `next_attempt_at`, `cost_paise` (089). Existing rows default to `kind='manual'`. |
| `subscriptions` | Add `allow_loyalty`, `allow_automation`, `monthly_message_limit` (091), the same pattern as `allow_customers` (048). |
| `audit_logs` | Extend the `event_type` CHECK constraint with new event types (§5.5). **[verify constraint name and values in migration 002]** |
| `bills` | **No change.** Redemption is a normal `discount_amount`, linked by the ledger's `bill_id`. |
| `items`, `bill_items`, `tables` | No change. |

### 5.2 New tables

**087: customer profile**
```
customers  (+)
  birthday            DATE NULL
  anniversary         DATE NULL
  preferred_table_id  UNIQUEIDENTIFIER NULL        -- owner override, no FK (same style as bills.price_list_id)
  notes               NVARCHAR(500) NULL
  marketing_consent   NVARCHAR(12) NOT NULL DEFAULT 'unknown'  -- 'unknown'|'granted'|'denied'
  consent_source      NVARCHAR(20) NULL            -- 'billing'|'qr_order'|'online_store'|'owner'|'import'
  consent_at          DATETIME2 NULL
  birthday_md         AS (CASE WHEN birthday IS NULL THEN NULL
                          ELSE MONTH(birthday)*100 + DAY(birthday) END) PERSISTED
  anniversary_md      (same pattern) PERSISTED
  referral_code       NVARCHAR(12) NULL            -- phase 5
  referred_by         UNIQUEIDENTIFIER NULL        -- phase 5
IX_customers_business_birthday    (business_id, birthday_md)    WHERE birthday_md IS NOT NULL
IX_customers_business_anniversary (business_id, anniversary_md) WHERE anniversary_md IS NOT NULL
UQ_customers_referral_code        (business_id, referral_code)  WHERE referral_code IS NOT NULL

customer_tags (id PK, business_id, customer_id FK→customers CASCADE, tag NVARCHAR(40), created_at)
  UQ (customer_id, tag)       IX (business_id, tag)
customer_feedback (id PK, business_id, customer_id FK, bill_id NULL, rating TINYINT NULL, comment NVARCHAR(500) NULL,
                   source NVARCHAR(20), created_at)                 -- phase 5
```
Feb 29 birthdays are matched on Feb 28 in non-leap years (rule documented in §10.1).

**088: loyalty**
```
loyalty_settings (business_id PK, enabled BIT, earn_points INT, earn_per_amount DECIMAL(10,2),
   earn_base NVARCHAR(12) ('paid'|'subtotal'|'total'), point_value DECIMAL(10,4), min_redeem_points INT,
   max_redeem_pct DECIMAL(5,2), expiry_days INT NULL, earn_on_redeemed BIT, updated_at, updated_by)
loyalty_tiers (id PK, business_id, name, min_spend_12m DECIMAL(14,2), min_visits_12m INT, earn_multiplier DECIMAL(4,2),
   perk_text NVARCHAR(200), sort_order TINYINT)             UQ (business_id, name)
loyalty_ledger (
   id UNIQUEIDENTIFIER PK, business_id, customer_id FK,
   kind NVARCHAR(10)  -- 'earn'|'redeem'|'expire'|'adjust'|'reverse'|'bonus'|'referral'
   points INT NOT NULL,                       -- signed
   bill_id UNIQUEIDENTIFIER NULL,             -- source bill (no FK: bills are never hard-deleted, keep style)
   reverses_id UNIQUEIDENTIFIER NULL,         -- 'reverse' rows point at the row they undo
   expires_at DATETIME2 NULL, remaining INT NULL,   -- FIFO bookkeeping on 'earn' rows only
   note NVARCHAR(200) NULL, created_by UNIQUEIDENTIFIER NULL, created_at DATETIME2)
IX_loyalty_ledger_customer (business_id, customer_id, created_at) INCLUDE (kind, points)
UQ_loyalty_ledger_bill_kind (bill_id, kind) WHERE bill_id IS NOT NULL AND kind IN ('earn','redeem')
IX_loyalty_ledger_expiry (business_id, expires_at) WHERE kind = 'earn' AND remaining > 0
loyalty_rewards (id PK, business_id, name, points_cost INT, reward_type ('item'|'percent'|'amount'), value, item_id NULL,
   is_active BIT, valid_from, valid_to)                      -- phase 4
loyalty_redemptions (id PK, business_id, customer_id, reward_id, bill_id NULL, status, code, created_at)  -- phase 4
```
**Balance = `SUM(points)`.** Nothing is updated in place except `remaining` on `earn` rows used for FIFO expiry. The filtered unique index makes a retried or offline-replayed bill earn or redeem at most once.

**089: messaging core**
```
message_templates (id PK, business_id, kind, channel, language, name, body NVARCHAR(1000), provider_template NVARCHAR(100) NULL,
   approval_status ('none'|'pending'|'approved'|'rejected'), is_default BIT, is_active BIT, updated_at)
   UQ (business_id, kind, channel, language, name)
segments (id PK, business_id, name, rules NVARCHAR(MAX) /*JSON*/, is_system BIT, last_count INT, last_counted_at, created_by, created_at)
campaigns (id PK, business_id, name, channel, template_id, body NVARCHAR(1000),
   audience_type ('segment'|'filter'|'manual'), segment_id NULL, filter_json NVARCHAR(MAX) NULL,
   status ('draft'|'scheduled'|'running'|'paused'|'completed'|'cancelled'|'failed'),
   schedule_type ('now'|'once'|'recurring'), scheduled_for DATETIME2 NULL, recurrence NVARCHAR(100) NULL /*RRULE-lite*/,
   next_run_at DATETIME2 NULL, offer_json NVARCHAR(MAX) NULL, estimated_cost_paise INT,
   created_by, created_at, started_at, completed_at, cancelled_at)
   IX (business_id, status, next_run_at)
campaign_recipients (campaign_id FK CASCADE, customer_id FK, business_id, status, message_id NULL)   -- frozen audience snapshot
   PK (campaign_id, customer_id)
-- campaign_messages (existing) gains kind/campaign_id/automation_id/dedupe_key/etc. (see 5.1)
UQ_campaign_messages_dedupe (business_id, customer_id, kind, dedupe_key) WHERE dedupe_key IS NOT NULL
IX_campaign_messages_status_next (status, next_attempt_at) WHERE status IN ('queued','retry')
message_events (id PK, message_id FK→campaign_messages, business_id, event ('sent'|'delivered'|'read'|'failed'|'replied'|'stop'),
   provider_payload NVARCHAR(MAX) NULL, occurred_at)       -- needs provider webhooks (phase 4)
consent_log (id PK, business_id, customer_id, action ('granted'|'denied'|'opted_out'|'opted_in'), source, actor_user_id NULL,
   evidence NVARCHAR(200) NULL, created_at)                 -- append-only
```
The partial unique index on `dedupe_key` is what makes "birthday 2027" and "campaign X to customer Y" idempotent even if the scheduler runs twice.

**090: automations**
```
engagement_settings (business_id PK, send_hour_local TINYINT DEFAULT 11, quiet_start TINYINT, quiet_end TINYINT,
   max_msgs_per_customer_30d TINYINT DEFAULT 4, min_gap_days TINYINT DEFAULT 3, drink_categories NVARCHAR(500) NULL,
   default_channel NVARCHAR(10), updated_at)
automation_workflows (id PK, business_id, key NVARCHAR(40) /*'birthday', 'inactive_60', …, or 'custom'*/, name, is_system BIT,
   trigger_type ('date_field'|'event'|'inactivity'|'schedule'), trigger_json NVARCHAR(MAX), conditions_json NVARCHAR(MAX),
   enabled BIT DEFAULT 0, priority TINYINT, version INT, updated_by, updated_at)
automation_steps (id PK, workflow_id FK CASCADE, business_id, position TINYINT, step_type ('send'|'wait'|'branch'|'bonus_points'|'tag'|'notify_staff'),
   config_json NVARCHAR(MAX))
automation_enrollments (id PK, workflow_id FK, business_id, customer_id FK, status ('active'|'completed'|'exited'|'failed'),
   current_step TINYINT, next_run_at DATETIME2, started_at, exited_reason NVARCHAR(40) NULL)
   UQ (workflow_id, customer_id, enrollment_key)       -- enrollment_key = e.g. '2027' for birthday
   IX (status, next_run_at)
automation_runs (id PK, business_id, workflow_id NULL, kind, started_at, finished_at, evaluated INT, enrolled INT, queued INT,
   skipped INT, error NVARCHAR(500) NULL)              -- observability for every tick
```
Phases 1 to 3 do not need `automation_steps` or `automation_enrollments`: the eight system automations are single-step and keyed by `dedupe_key`. Create those two tables in phase 4 to avoid shipping unused schema.

**091: derived cache and entitlements**
```
customer_metrics (customer_id PK FK CASCADE, business_id, visits INT, lifetime_spend DECIMAL(14,2), avg_bill DECIMAL(12,2),
   first_visit DATETIME2, last_visit DATETIME2, median_gap_days DECIMAL(6,1) NULL, spend_12m DECIMAL(14,2), visits_12m INT,
   tier_id NULL, segment NVARCHAR(16), fav_item_id NULL, fav_category NVARCHAR(100) NULL, fav_table_id NULL, points_balance INT,
   refreshed_at DATETIME2)
   IX (business_id, segment) IX (business_id, last_visit)
campaign_stats (campaign_id PK FK CASCADE, business_id, audience INT, queued INT, sent INT, delivered INT, read INT, failed INT,
   replied INT, converted INT, revenue DECIMAL(14,2), refreshed_at)
subscriptions (+) allow_loyalty BIT DEFAULT 1, allow_automation BIT DEFAULT 0, monthly_message_limit INT NULL
```

> **Design decision: a derived cache.** The current rule is "visits, spend and last visit are computed from bills, never stored". I keep it for the profile and list screens. But the scheduler must evaluate every customer of every business, and a per-customer `CROSS APPLY` over bills at that scale is not workable. `customer_metrics` is a **rebuildable cache**: it is never read for money (balance for redemption always comes from the ledger), it can be dropped and recomputed, and it is stamped with `refreshed_at`. The alternative of computing every segment on demand is viable up to a few thousand customers per business; it should be benchmarked in phase 2 before committing **[verify with the largest real business]**.

**092 (phase 5): referrals** use `customers.referral_code`/`referred_by` plus `referral_rewards`. Rows record referrer, referee, qualifying bill and the status of the points credit.

### 5.3 Relationships

```
businesses 1─* customers 1─* loyalty_ledger        customers 1─1 customer_metrics
                          1─* customer_tags         customers 1─* campaign_messages ─* message_events
                          1─* consent_log           campaigns 1─* campaign_recipients ─1 customers
businesses 1─* campaigns ─* campaign_messages       campaigns *─1 message_templates, segments
businesses 1─1 loyalty_settings, engagement_settings   1─* loyalty_tiers, message_templates, segments, automation_workflows
bills ─(bill_id, no FK)─ loyalty_ledger             bills.customer_phone ≈ customers.phone (canonical match, not a FK)
```
The bill-to-customer link stays phone-based (`billPhoneMatch`). I do not add `bills.customer_id`: it would touch the hottest table, break old installed apps that never send it, and 5 write paths would need to maintain it.

### 5.4 Indexing summary
Every new index leads with `business_id`. Filtered indexes are used for the sparse columns (`birthday_md`, `dedupe_key`, queue status). Reuse the existing `(business_id, customer_phone)` index on `bills` and add `bills (business_id, status, finalized_at) INCLUDE (customer_phone, total, discount_amount, round_off)` only if the metrics refresh plan shows a scan **[verify with the actual plan]**. `bill_items (item_id)` is already indexed.

### 5.5 Multi-business isolation
- Every query filters on `business_id` taken from the JWT, never from the body.
- A foreign id from the request (`customer_id`, `campaign_id`, `template_id`) is always looked up with `AND business_id = @business_id` before use. A 404, not a 403, when absent.
- Scheduler jobs iterate per business and carry the business id through every call.
- Tests (§14) include a cross-tenant case for every new route.
- Consider a database constraint that `campaign_messages.customer_id`'s customer has the same `business_id` (composite FK on `(business_id, customer_id)` to `customers` with a unique key on that pair). It is cheap and removes a class of bugs.
- New audit event types: `loyalty_adjust`, `loyalty_settings_update`, `campaign_create`, `campaign_send`, `campaign_cancel`, `automation_toggle`, `consent_change`, `customer_export`.

### 5.6 Retention
Message bodies contain personal data. Keep `campaign_messages.body` for 180 days then null it. Keep `consent_log` and `loyalty_ledger` indefinitely (legal and financial). Customer erasure requests anonymise name and phone and keep ledger rows (§12.2).

---

## 6. Backend Architecture

### 6.1 Module layout (new files; each small, pure where possible)

```
src/loyalty.js            earn/redeem/reverse/expire/balance                    (money logic, heavily tested)
src/customerInsights.js   favourites, cadence, segment classification            (pure functions + SQL helpers)
src/customerMetrics.js    refresh customer_metrics per business (batched)
src/segments.js           rule JSON -> parameterised SQL, system segment defs
src/templates.js          placeholder renderer, defaults (en, mr), validation
src/messaging/            channel adapters behind one interface
    index.js              send({channel, ...}) -> { sent, skipped, error, providerRef }
    whatsappSmsala.js     wraps sendCampaignMessage (exists)
    whatsappMeta.js       wraps metaSend with named templates (exists)
    sms.js, email.js      phase 5
src/messageQueue.js       enqueue, caps, retry/backoff, drain
src/campaigns.js          campaign lifecycle, audience snapshot, run, recurring next-run
src/automations.js        evaluates the system automations; (phase 4) workflow engine
src/engagementTick.js     the scheduler entry point
src/routes/loyalty.js, routes/campaigns.js, routes/engagement.js, routes/engagementInternal.js, additions to routes/customers.js
```
Business logic lives in the `src/*.js` modules, not in route files, so the tick and the HTTP routes share it.

### 6.2 Services in detail

**Loyalty (`loyalty.js`)**
- `pointsForBill(bill, settings, tier)`: pure, returns an integer.
- `earnForBill(billId)`: after commit, not awaited, never throws. Reads the bill, skips if not finalized, if unpaid credit, if no phone, if loyalty disabled, or if a row for `(bill_id,'earn')` exists. Insert is protected by the unique index (catch duplicate-key and ignore). Writes `expires_at` and `remaining`.
- `redeemInTx(tx, businessId, customerId, points, billTotals)`: **inside the bill transaction**. Locks the customer's ledger (`UPDLOCK, HOLDLOCK` on the balance read), clamps to balance, `max_redeem_pct` and the payable, writes the `redeem` row and returns the applied ₹. The bill route adds that to `discount_amount`.
- `reverseForBill(billId)`: on void and on return (proportional for returns). Writes `reverse` rows referencing the originals.
- `expireDue(now)`: nightly. For `earn` rows past `expires_at` with `remaining > 0`, writes `expire` rows and zeroes `remaining`. Idempotent.
- `adjust(businessId, customerId, points, note, userId)`: owner only, note required, audited.
- `getBalance`, `getLedger`, `lookupByPhone`.

**Insights (`customerInsights.js`, `customerMetrics.js`)**
- `favouriteItems(customerId, n)`: weighted by quantity and recency (half-life 180 days).
- `favouriteTable`: requires ≥3 dine-in visits and ≥50% share of table visits, unless `preferred_table_id` is set.
- `cadence`: median gap, needs ≥3 finalized bills (two gaps); under that it returns null and fallbacks apply.
- `classify(metrics, now, settings)` returns the segment: `new` · `repeat` · `regular` (≥N visits in 90 days) · `vip` (tier) · `at_risk` (days since last visit > 1.5 × median gap) · `lapsed` (>90 days).
- `refreshMetrics(businessId, {sinceHours})`: batched `MERGE` per business, only customers with a bill, ledger row or consent change since the last refresh. Runs in the nightly tick and on demand for one customer when a profile opens.

**Segments (`segments.js`)**: rule tree to SQL against `customer_metrics` joined to `customers`. Whitelisted fields and operators in a fixed map (as `SORT_COLUMNS` does today), every value a bound parameter, nesting depth ≤ 3, size ≤ 20 conditions. Returns count and (capped) ids.

**Campaigns (`campaigns.js`)**
1. *Create/update* validates template, audience, channel entitlement.
2. *Estimate* computes eligible count (not opted out, consent granted, valid phone, not messaged by the frequency cap) and cost.
3. *Launch* freezes the audience into `campaign_recipients`, writes `campaign_messages` as `queued` (dedupe key `camp:<id>`), flips status to `running`.
4. *Drain* is done by the queue. When no rows remain, the campaign becomes `completed` and stats are computed.
5. *Recurring* campaigns compute `next_run_at` and relaunch, each run with its own dedupe key `camp:<id>:<run date>`.
6. *Cancel/pause* stops draining immediately; queued rows become `cancelled`.

**Message queue (`messageQueue.js`)** drains `queued` and `retry` rows in order of priority (transactional > birthday/anniversary > points expiry > win-back > promotional). It enforces, per business: the daily cap (shared with manual sends, today's count query reused), the monthly limit, quiet hours, per-customer frequency cap and `min_gap_days`. It sends sequentially with a small delay, honours the provider rate, and writes the outcome (§12.3).

### 6.3 Background jobs and scheduling

| Job | Cadence | Does |
|---|---|---|
| `tick` | every 5 minutes | Starts due campaigns (`next_run_at <= now`), drains the queue, retries. |
| `daily` | 03:00 IST | `refreshMetrics`, `expireDue`, tier recalculation, retention purge. |
| `automations` | hourly, sends only inside each business's `send_hour_local` window | Evaluate the system automations, enrol, queue. |
| `webhook` | on demand | Provider delivery events (phase 4). |

**Trigger mechanism (recommended).** `POST /internal/engagement/tick` authenticated by its own bearer key (`ENGAGEMENT_TICK_KEY`), the same pattern as `/internal/billing`. An external scheduler calls it every 5 minutes (Windows Task Scheduler, Azure, or cron on the host, depending on the answer to §15.3 Q5). This survives iisnode recycling. The handler takes `sp_getapplock('vittam_engagement_tick')` with zero wait, so overlapping calls and multiple instances are safe. It returns after a bounded time budget (for example 60 s) and the next call continues. Each run writes an `automation_runs` row.

An in-process `setInterval` fallback is deliberately **not** in the plan. On IIS the app pool may be stopped for hours, and silent non-execution is the failure mode I want visible. Add a health check: if the last successful tick is older than 15 minutes, the admin dashboard shows a warning **[verify admin UI hook]**.

### 6.4 Event-based automation
Event-driven triggers (first visit, second visit, welcome back) hook the same places `upsertCustomer` is called. Rather than send inline, they only **enqueue an evaluation**: `earnForBill` already runs after commit, so it also inserts a lightweight `customer_events` row (`bill_finalized`, `customer_created`) and the next tick processes events. This keeps billing latency unchanged, tolerates a crash (events persist), and removes the need for a real message bus. Add table `customer_events (id, business_id, customer_id, type, ref_id, occurred_at, processed_at)` in 090 with an index on `(processed_at, occurred_at)`. It also serves the activity timeline (FR-A8).

### 6.5 Notification integrations
- **WhatsApp via SMSala** (existing): free text, two variables. Works today. No delivery webhook known **[verify with SMSala docs]**.
- **WhatsApp via Meta Cloud API** (existing sender): named-parameter templates, delivery and read webhooks available. Requires approved templates per kind (§12.1). Preferred target for automations.
- **SMS**: SMSala SMS endpoint **[verify]** or another provider; India requires DLT registration (header, template ids). Phase 5.
- **Email**: new dependency and sender domain (SPF/DKIM). Phase 5. Customer emails are not captured today (`customers` has no email column; add one in 087's phase 5 successor).
- **Push to staff**: `fcm.js`, new `notify_birthday` preference on `user_notify_prefs`.
- **In-app**: WebSocket `broadcast(businessId, {type:'campaign'})` to refresh progress live.

### 6.6 Security and permissions
Detailed in §12. In short: owner for everything, cashier for lookup and redeem, `customersEnabled` on every route, internal endpoints only by key, rate limits on sends.

---

## 7. Frontend Architecture

### 7.1 Fit with the existing app
- Entry point stays **Settings → Customers** (gated by `session.customersEnabled`, `settings_screen.dart:534`). The Customers screen becomes the hub of a tabbed **Engagement** area, rather than a new top-level menu, because the owner-only setting is already placed there and the bottom navigation is crowded **[verify with the owner persona]**.
- New API functions go in `api.dart` in a labelled section, following `getCustomers`, `getCustomerIds`, `setCustomerOptOut`.
- New Riverpod providers for settings and dashboard data (`loyalty_provider.dart`, `engagement_provider.dart`) in `lib/providers/`, registered in `providers.dart`. Large lists keep the existing injected-loader pattern so screens stay testable.
- Models in `lib/models/models.dart` (or a new `engagement_models.dart` if the file is already large). Strings in both `.arb` files. Charts with `fl_chart`. Exports reuse `export_sheet.dart`, `xlsx_writer.dart`.
- Split the work out of `customers_screen.dart` (1,564 lines) into `lib/screens/engagement/…` as new screens are added, and leave the existing list screen mostly intact.
- Offline: engagement screens are online-only (they are owner back-office). Billing-time redemption must work offline (§8.2).

### 7.2 Navigation

```
Settings
 └─ Customers & Offers                      (existing entry)
     ├─ Overview            (dashboard)      [new]
     ├─ Customers           (existing list)  [extended: segment chips, profile]
     ├─ Campaigns           (list, builder)  [new]
     ├─ Automations         (list, builder)  [new, phase 3 list / phase 4 builder]
     ├─ Loyalty             (rewards, tiers) [new]
     ├─ Templates                            [new]
     ├─ Reports                              [new]
     └─ Settings (loyalty, messaging, consent, channels)
```
On desktop widths the tabs become a left rail. On phones, a segmented top bar with Overview, Customers, Campaigns, More.

### 7.3 Screens

| # | Screen | Purpose and content | Key actions | Filters / tables / charts | States |
|---|---|---|---|---|---|
| 1 | **Engagement Overview** | KPI cards: customers, active 90d, new this month, repeat rate, points outstanding, messages sent 30d, campaign revenue 30d. Alerts: "12 birthdays this week", "340 points expiring", "tick not run". | Jump to segment, start campaign, enable automation | Date range chips. Line chart (new vs returning), bar (segments). Recent activity list. | Loading skeleton (reuse `skeletons.dart`), empty (no customers yet), error with retry, "feature disabled" (admin switched off) |
| 2 | **Customers (extended)** | Existing list plus segment chips (Regulars, VIP, Lapsed, Birthdays this week, Points expiring) and tier badge and points column. | Open profile, multi-select, "Message" or "Add to campaign", export | Existing filters + tier + consent + birthday month. Paged table. | Existing states + "no consent" badge |
| 3 | **Customer 360° Profile** | Header (name, phone, tier, consent). Tabs: **Overview** (stats, favourites, favourite table, cadence, spend trend), **Visits** (existing bills screen, embedded), **Loyalty** (balance, ledger, adjust), **Messages** (history, status), **Details** (birthday, anniversary, notes, tags, preferred table). | Edit details, adjust points, toggle opt-out/consent, send one-off message, open statement | Ledger table (date, kind, points, bill, note). Sparkline of monthly spend. | Loading, not found, no visits yet, restricted view for cashier |
| 4 | **Loyalty & Rewards** | Earn rules form with a live example ("₹1,000 earns 200 points; 1 point = ₹1; effective rebate 20%" with a warning above a threshold), redeem limits, expiry, tiers table, reward catalogue (phase 4), referral settings (phase 5), liability summary. | Save (audited), enable/disable | Tier table. Points issued/redeemed/expired chart. | Disabled state with explainer, validation errors, unsaved-changes guard |
| 5 | **Segments** | System and saved segments with live counts. Rule builder (field, operator, value rows, AND/OR). | Create, edit, duplicate, delete, "use in campaign", export | Preview count and 10 sample customers. | Counting spinner, "0 customers", invalid rule |
| 6 | **Campaigns list** | All campaigns with status, channel, audience, scheduled time, sent/converted. | New, duplicate, pause, cancel, open report | Filters: status, channel, date. | Empty state with a template gallery |
| 7 | **Campaign Builder** (stepper) | 1 Goal and name → 2 Audience (segment/filter/manual, live count, excluded counts shown: opted out, no consent, over frequency cap) → 3 Channel and template (preview with a real customer, test send) → 4 Offer (optional: bonus points, discount note) → 5 Schedule (now, once, recurring) → 6 Review (cost estimate, daily-cap check, conflicts) | Save draft, test send, schedule, launch | Preview pane, cost, cap bar | Over daily cap (blocked with the date it fits), conflict warning (another campaign hits the same customers within 3 days), template not approved, channel not enabled |
| 8 | **Automations** | List of system automations (birthday, anniversary, welcome, second visit, miss-you, VIP, points expiry…) with toggle, last run, messages in 30 days, conversion. Settings per automation (days before, template). | Enable, edit parameters, preview for a customer, view activity | Per-automation sparkline. | All off by default, with a first-run explainer on cost and consent |
| 9 | **Automation Workflow Builder** (phase 4) | Canvas of steps: trigger, condition, wait, send, branch, tag, bonus. Form-based list view on phones. | Add/reorder steps, validate, simulate on a sample customer, publish (versioned) | Validation panel (loops, missing template, over-frequency) | Draft vs published, unsaved changes, version history |
| 10 | **Message Templates** | Templates per kind, channel, language. Editor with placeholder chips, character counter, preview. Shows provider approval status. | Create, edit, set default, submit for approval (phase 4), duplicate | Filter by kind/channel/status | Invalid placeholder, too long, not approved |
| 11 | **Analytics & Reports** | Tabs: Retention (rate, repeat rate, cohort), Value (CLV, spend by segment), Loyalty (issued/redeemed/expired, liability, redemption rate), Campaigns (funnel and revenue), Engagement (messages by kind, opt-outs). | Date range, compare period, export CSV/XLSX | `fl_chart` line, bar, funnel (as stacked bar), heatmap table for cohorts | Insufficient data note (< 30 days or < 50 customers), stale-cache stamp ("updated 03:10") |
| 12 | **Settings & Integrations** | Messaging: channels, daily limit display, quiet hours, send hour, frequency cap. Consent: policy text for the billing prompt, default state for new customers. Staff permissions. Integration status (WhatsApp connected, SMS, email) is read-only for owners because the sender is Vittam-managed. | Save, send test message | n/a | Channel unavailable, "contact Vittam support" |

### 7.4 Changes to existing screens
- **Billing (`home_screen.dart`)**: after the phone is entered, call `GET /api/loyalty/lookup`; show "Rahul · Gold · 450 pts (₹450)" and a **Redeem** control (visible to owner and cashier). A consent checkbox ("Customer agrees to receive offers on WhatsApp") and optional birthday/anniversary fields in the existing customer dialog, collapsed by default so billing speed does not suffer.
- **Receipt and invoice PDF / WhatsApp bill message**: points earned and balance line (`invoice_pdf.dart`, `receipt_labels.dart`, `receipt.js`, `invoiceHtml.js`). Behind a setting.
- **QR order page (`public_order.js`) and online store**: optional phone consent checkbox.
- **Tables screen**: a "Birthday guest, favourite T4" card for staff (phase 3).
- **Offline queue (`offline_service.dart`, `sync_service.dart`)**: carry `redeem_points` with the queued bill and reconcile the amount actually applied on sync.

### 7.5 Important UI states (all screens)
Loading skeleton, empty with a call to action, error with retry (the existing pattern), feature-disabled by admin (`customers_disabled` error), trial-limit message (25 per day), offline banner (`connectivity_bar.dart`), long-running send progress via WebSocket, destructive confirmations (cancel campaign, adjust points), role-restricted views.

---

## 8. API Planning

All under `/api`, guarded by `requireAuth` + `ownerOnly` (unless noted) + `customersEnabled`. Bodies validated, ids with `UUID_RE`, bound parameters only, `{ error }` JSON on failure, 404 for another tenant's id.

### 8.1 Billing integration (critical path, details)

- **Earn.** Called after commit from all finalize paths. A catch-up sweep in the daily job finds finalized, non-credit bills with a phone and no `earn` row in the last 14 days, so a missed path cannot lose points silently. Credit bills earn when the credit is collected (`creditPayments.js`, settlement), not at sale, so unpaid credit cannot be farmed. Points are earned on the **amount paid after discounts**, excluding tax and charges (default; configurable).
- **Void** (`DELETE /api/bills/:id`) and **returns** (`POST /:id/returns`, proportional): call `reverseForBill` after commit. If the customer already spent the points, the balance goes negative and the next earn offsets it (rule to confirm, §15.3).
- **Walk-in with no phone**: no points. The app prompts for a phone when loyalty is on.

### 8.2 Redemption (the one place a side effect is inside the sale)
`POST /api/bills` and `PUT /:id/finalize` accept an optional `redeem_points`. Inside the existing bill transaction: lock and read the balance, clamp to balance, `max_redeem_pct` and payable, write the `redeem` row, add the ₹ value to `discount_amount`, and return `loyalty: { redeemed_points, redeemed_amount, balance_after }` so the app shows what was **actually** applied. **A redemption never fails a sale**: if clamped to zero the bill goes through without it. Offline replays (`client_bill_id`) are idempotent through `(bill_id, 'redeem')`. The route must feed the clamped discount into the existing totals code, so GST, round-off and reports stay consistent. This needs a careful read of how `discount_amount` is distributed over items for GST (`bills.js` ~lines 391 to 500, `gstReports.js`) before it is built **[verify; highest-risk item]**. A per-business flag (`loyalty_settings.enabled`) is the kill switch.

### 8.3 Endpoint catalogue

**Customers (extend `routes/customers.js`)**
| Method & path | Purpose |
|---|---|
| `GET /customers/:id/profile` | Profile, metrics, favourites, favourite table, cadence, balance, tier, consent, last 10 visits |
| `PUT /customers/:id` | Edit birthday, anniversary, notes, preferred table, tags |
| `PUT /customers/:id/consent` | `{status, source}`, logs to `consent_log` |
| `GET /customers/:id/messages` | Message history for the customer |
| `GET /customers?segment=…&tier=…&birthday_month=…&consent=…` | Adds filters to the existing list |
| `GET /customers/ids?…` | Existing; cap raised only if the campaign path needs it (campaigns resolve audiences server-side, so no) |
| `GET /customers/export` | CSV, audited (`customer_export`) |
| `POST /customers/message` | Existing, kept for backward compatibility; internally uses the same queue |

**Loyalty (`routes/loyalty.js`)**
| Method & path | Role | Purpose |
|---|---|---|
| `GET/PUT /loyalty/settings` | owner | Rules; PUT audited |
| `GET/PUT /loyalty/tiers` | owner | Tier definitions |
| `GET /loyalty/lookup?phone=` | owner, cashier | Balance, tier, max redeemable for this bill total |
| `GET /loyalty/customers/:id/ledger` | owner | Paged ledger |
| `POST /loyalty/customers/:id/adjust` | owner | `{points, note}`, note required, audited |
| `GET/POST/PUT/DELETE /loyalty/rewards` | owner | Phase 4 |
| `POST /loyalty/redeem-reward` | owner, cashier | Phase 4 |
| `GET /loyalty/summary` | owner | Issued, redeemed, expired, liability |

**Segments, templates (`routes/engagement.js`)**
| Method & path | Purpose |
|---|---|
| `GET/POST/PUT/DELETE /engagement/segments`, `GET /engagement/segments/:id/preview` | Segment CRUD, count and sample |
| `GET/POST/PUT/DELETE /engagement/templates`, `POST /engagement/templates/preview` | Templates; render with a sample customer |
| `GET/PUT /engagement/settings` | Send hour, quiet hours, frequency cap, drink categories |

**Campaigns (`routes/campaigns.js`)**
| Method & path | Purpose |
|---|---|
| `GET /campaigns`, `POST /campaigns` | List, create draft |
| `GET/PUT/DELETE /campaigns/:id` | Read, edit (draft or scheduled only), archive |
| `POST /campaigns/:id/estimate` | Audience count with exclusion reasons, cost, cap check |
| `POST /campaigns/:id/test` | Send one test to the owner's phone |
| `POST /campaigns/:id/launch` | Run now or schedule (limiter: `whatsappLimiter`) |
| `POST /campaigns/:id/pause` · `/resume` · `/cancel` | Lifecycle |
| `GET /campaigns/:id/report` | Funnel and conversions |
| `GET /campaigns/:id/messages?status=` | Per-recipient result, paged |

**Automations**
| Method & path | Purpose |
|---|---|
| `GET /engagement/automations` | System automations with state and 30-day stats |
| `PUT /engagement/automations/:key` | Enable/disable, parameters, template |
| `GET /engagement/automations/:key/preview?customer_id=` | Rendered message and whether this customer qualifies |
| `GET /engagement/activity` | What was sent, why, result |
| Phase 4: `CRUD /engagement/workflows`, `POST /engagement/workflows/:id/publish`, `POST …/simulate` | Builder |

**Analytics**
`GET /engagement/analytics/overview`, `/retention`, `/clv`, `/loyalty`, `/campaigns`, `/engagement`, each with `from`, `to`, `compare`.

**Internal and webhooks (not user-callable)**
| Path | Auth | Purpose |
|---|---|---|
| `POST /internal/engagement/tick` | `ENGAGEMENT_TICK_KEY` bearer | Scheduler entry |
| `GET/POST /webhooks/whatsapp` | Meta verify token + `X-Hub-Signature-256` | Delivery, read, replies, STOP (phase 4) |
| `POST /webhooks/smsala` | **[verify provider capability]** | Delivery receipts |

**Admin (`/admin`)**: toggles for `allow_loyalty`, `allow_automation`, `monthly_message_limit`, plus a per-business view of engagement usage. Clear `customersAllowed` cache on save, as exists.

### 8.4 Common behaviour
Pagination `limit`/`offset` with `PAGE_MAX=100`. Idempotency on mutating sends via `Idempotency-Key` header or natural dedupe keys. Standard error shapes as in existing routes. All new routes get tests (§14).

---

## 9. Campaign Management Design

### 9.1 Lifecycle
`draft → scheduled → running → completed`, with `paused`, `cancelled` and `failed` branches. Edits are allowed in `draft` and `scheduled` only. Launching freezes the audience.

### 9.2 Audience resolution (at launch, not at save)
1. Resolve the segment or filter against `customer_metrics` (refreshed within 24 h) and `customers`.
2. Exclude, and count by reason: opted out; consent not `granted`; invalid phone (`normalisePhone` null); duplicate number after normalisation; messaged within `min_gap_days`; at the 30-day frequency cap; already in another running campaign; no phone for the channel (email).
3. Show the reason counts in the builder so "why only 180 of 400?" is answered on screen.

### 9.3 Conflict handling
- **Same customer, many campaigns:** one customer receives at most one engagement message per day; priority order is transactional, birthday/anniversary, points expiry, win-back, promotional. Losers are deferred (up to 3 days) rather than dropped.
- **Overlapping schedules:** on save the builder lists other campaigns within ±24 h hitting more than 20% of the same audience.
- **Daily cap exceeded:** a campaign needing 800 with 500 left is not rejected. It is split across days in priority order, and the builder states the finish date. (Today's endpoint rejects with 429; the new path deliberately differs, and the legacy `POST /customers/message` keeps its behaviour.)
- **Recurring:** each run is its own set of messages with a dedupe key per run date.

### 9.4 Sending and failure handling
`queued → sending → sent | failed | retry → failed`. Retry only transient failures (timeouts, 5xx, rate limit) with 5 min, 30 min, 3 h backoff and a maximum of 3 attempts. Permanent failures (invalid number, not on WhatsApp, template rejected, opted out by reply) are not retried and mark the customer's phone `undeliverable` after repeated hits so they leave future audiences. A crash mid-send leaves rows `queued`/`sending`; the next tick resets `sending` rows older than 10 minutes to `retry`. This fixes a documented limitation of today's `sendQueued`, which leaves rows `queued` after a restart (comment at `routes/customers.js` "ponytail: in-process background loop").

### 9.5 Reporting and conversion
- **Funnel:** audience → queued → sent → delivered → read → replied → converted. Delivered and read need webhooks (phase 4). Until then the report shows sent and failed honestly and hides the rest instead of showing zeros.
- **Conversion** = a finalized bill by that customer within the attribution window (default 7 days, configurable per campaign) after the message `sent_at`. **Revenue** = sum of those bills' payable amount. A customer converts once per message. Last-touch if two campaigns qualify. This is attribution, not proof of causation, and the UI says "bills within 7 days of the message".
- Computed at report time for the open window and cached in `campaign_stats` once the window closes.
- **Cost:** `cost_paise` per message from a per-channel rate table (config) so the owner sees an estimate and Vittam can see usage by business.

---

## 10. Automation Workflows

All times IST. Unless stated, every automation is **off by default**, and shares the guards in §10.10.

### 10.1 Birthday
- **Trigger:** `customers.birthday_md` equals the date N days ahead (default 7, so the owner can prepare), re-checked daily. Feb 29 birthdays fire on Feb 28 in non-leap years.
- **Conditions:** consent granted, not opted out, at least 1 visit in the last 365 days (do not message people who never came back), loyalty/offer configured or not.
- **Actions:** (1) message with wish and a personal offer (bonus points, or a note); (2) if the customer has a favourite table, push to staff on the day: "Birthday guest tonight: Rahul, favourite T4"; (3) credit bonus points if configured, valid until birthday + 15 days.
- **Timing:** message at `send_hour_local` N days before, optional reminder on the day.
- **Dedupe key:** `birthday:<year>`.
- **Outcome / metric:** visit within 14 days of birthday; revenue.

### 10.2 Anniversary
Same as birthday on `anniversary_md`, with different wording and a table-for-two framing for restaurants. Dedupe `anniversary:<year>`. Conditions include a stored anniversary date, which is rare, so the screen shows "how many customers have it".

### 10.3 First-time customer follow-up
- **Trigger:** event `bill_finalized` where it is the customer's first finalized bill.
- **Conditions:** consent granted (consent must have been captured on that very bill), phone valid, not a bulk or wholesale bill (optional minimum spend).
- **Actions:** a thank-you after 24 hours with the points earned and balance, and an invitation to come back with a small incentive.
- **Timing:** next day at `send_hour_local`. Dedupe `welcome:<customer_id>`.
- **Outcome:** second-visit rate.

### 10.4 Second-visit encouragement
- **Trigger:** 14 days after the first visit with no second visit (window configurable 7 to 30).
- **Conditions:** exactly one finalized bill, welcome message sent at least 7 days ago, no other message within `min_gap_days`.
- **Actions:** one message with a small time-boxed incentive (e.g. 50 bonus points valid 14 days). No second reminder.
- **Dedupe:** `second:<customer_id>`. **Outcome:** conversion to repeat customer.

### 10.5 Inactive customer recovery
- **Trigger:** days since last visit exceeds the larger of (1.5 × the customer's median gap) and the fallback (default 45; also selectable as plain 30/60/90 tiers).
- **Conditions:** ≥2 lifetime visits, not already messaged for this absence, not currently in a campaign, consent granted.
- **Actions:** "We miss you" with a points bonus. If no visit after 21 more days, one final message with a stronger offer, then stop and tag `lapsed`.
- **Timing:** morning, weekday preferred. **Dedupe:** `miss:<last_visit_date>` (a new absence after a visit is a new key).
- **Outcome:** reactivation rate (visit within 30 days).

### 10.6 VIP customer appreciation
- **Trigger:** event: customer reaches VIP tier (upgrade), or tier anniversary.
- **Conditions:** tier ≥ VIP, consent granted.
- **Actions:** congratulation with perks; notify the owner; optional bonus points. Never promotional discounting to someone who already pays full price unless the owner enables it.
- **Dedupe:** `vip:<tier_id>:<year>`. **Outcome:** retention of VIPs (visit frequency maintained).

### 10.7 Favourite food notification
- **Trigger:** event: an item is created, re-activated, or back in stock (`stock_quantity` crossing 0), or added to a "new menu" batch by the owner.
- **Conditions:** the customer's top-3 favourite items (or categories) include the same category, visited in the last 120 days, consent granted, at most one such message per customer per week.
- **Actions:** "Your favourite X is back" or "New in Chinese Starters". Never sent for an item in the customer's own history that is merely unchanged.
- **Timing:** within the next send window, batched per day (one message per customer even if five items launch).
- **Dedupe:** `item:<item_id>`. **Outcome:** that item appears on a bill within 14 days.

### 10.8 Yearly returning customer reminder
- **Trigger:** customer's visit pattern is yearly (≥2 visits with gaps of 300 to 420 days, or 1 visit exactly 11 months ago with an occasion tag), fires 14 days before the expected anniversary of the last visit.
- **Conditions:** consent granted, no visit since.
- **Actions:** warm reminder referencing the last occasion ("Last year you celebrated here on 12 March"), optional table hold note.
- **Dedupe:** `yearly:<year>`. **Outcome:** booking or visit within 30 days.

### 10.9 Loyalty points expiry reminder
- **Trigger:** daily scan for `earn` rows with `remaining > 0` and `expires_at` in 7 days (and 1 day, optional).
- **Conditions:** total expiring ≥ configured minimum (for example 50 points), consent granted. A reminder is transactional in nature, but keep it consent-gated until legal confirms otherwise (§15.3).
- **Actions:** "300 points expire on Friday. Your bill could save ₹300."
- **Dedupe:** `exp:<yyyy-mm-dd>`. **Outcome:** redemption before expiry.

### 10.10 Guards on every automation and campaign
1. Consent `granted` and `opted_out = 0`.
2. Dedupe key unique index (idempotency).
3. Frequency cap per customer (default 4 per 30 days) and `min_gap_days` (default 3).
4. Daily and monthly business caps, priority-ordered; overflow is deferred, not dropped.
5. Quiet hours (default 21:00 to 09:00 IST) and `send_hour_local`.
6. Per-automation kill switch and a global business pause.
7. Template must be `approved` for the channel (Meta) or free-text-allowed (SMSala).
8. Every send, skip and the **reason for the skip** is logged (`automation_runs`, `campaign_messages`), so "why didn't Rahul get a message?" is answerable.

### 10.11 Workflow builder (phase 4)
The above are the preset workflows. The builder generalises them as `trigger → conditions → steps` with steps `send`, `wait`, `branch (if visited / if points > N)`, `bonus_points`, `tag`, `notify_staff`, `exit`. Enrollment is unique per (workflow, customer, key). A customer exits automatically on a visit, an opt-out, or when the step limit (≤10) or time limit (≤60 days) is hit. Publishing is versioned: in-flight customers finish on the version they entered. Publish runs validation (no cycles, every send step has a template, projected frequency within the cap).

---

## 11. Integration Requirements

| Channel / system | Status today | Needed | Notes |
|---|---|---|---|
| WhatsApp, SMSala | In use for campaigns. One template, 2 variables. | Add per-business throttling and retries | Cheapest path to start. No known delivery webhook **[verify]**. Free-text campaigns put the shared number at risk. |
| WhatsApp, Meta Cloud API | In use for bills, OTP, admin alerts (`metaSend`) | New templates per kind (marketing and utility category), webhook endpoint | Required for structured, personalised messages and for delivery/read. Meta must approve each template. Marketing messages are priced per message and need opt-in. |
| SMS | None | Provider, DLT registration (sender id and templates) in India | Phase 5. SMSala SMS may cover it **[verify]**. |
| Email | None | Provider (SES/SendGrid/SMTP), domain DNS, email column on `customers`, unsubscribe link | Phase 5. |
| FCM push | In place | New `notify_birthday` preference and message types | Staff, not customers. |
| WebSocket | In place | `campaign` and `loyalty` event types | Progress and live balance. |
| Admin portal | In place | New entitlement fields and usage view | Vittam staff only. |
| Anthropic API | SDK present | Optional drafting endpoint (phase 5), per-business allowance | Pattern: `purchase_scan_limit`. |
| External scheduler | None | One recurring HTTP call every 5 min | Hosting decision (§15.3 Q5). |

**Adapter contract** (`messaging/index.js`): `send({ channel, phone|email, template, vars, businessId, messageId }) → { sent, skipped, error, retryable, providerRef }`. The queue only knows this contract, so adding SMS or email adds an adapter and a template type, not queue logic.

---

## 12. Security & Privacy

### 12.1 WhatsApp template approval and sender risk
- Meta requires pre-approved templates for business-initiated messages and **opt-in** for marketing. Approval takes hours to days and can be rejected. Each kind (birthday, miss-you, points expiry, new dish, campaign) needs its own template with numbered or named variables, and Marathi variants if wanted. Plan on a template set owned by Vittam, not by each shop, since the sender is shared.
- Meta quality rating drops with blocks and reports. One abusive or over-eager business can degrade the number for all. Mitigations: defaults off, frequency caps, consent gating, STOP handling, per-business caps, and an admin-visible report of block/opt-out rate by business with an automatic pause above a threshold.
- Free-text campaigns through SMSala are simpler but carry the same shared-number risk, and the provider's own policy applies **[verify]**.

### 12.2 Privacy and consent
- **Today:** only `opted_out`. No proof of opt-in. **Required for the new system:** `marketing_consent` with source, timestamp and an append-only `consent_log`. Default `unknown`, which blocks marketing sends (transactional bill links are unaffected).
- **Capture points:** a checkbox on the billing customer dialog (default unticked), the QR order page, the online store checkout, the owner's manual import with a declaration that they hold consent, and a WhatsApp reply "YES" flow in phase 4.
- **STOP / opt-out:** honoured everywhere. Inbound STOP via webhook sets `opted_out` and logs it. Every promotional message ends with an opt-out line.
- **India's DPDP Act 2023** treats a phone number and birthday as personal data requiring notice and consent, and gives a right to correction and erasure. Vittam is the processor and the shop is the controller. Required: a consent notice text, an erasure/anonymise function, an export function (`customer_export`), and an update to `docs/legal` and the landing-page `PrivacyPolicy`/Terms. **Legal review is needed before launch [verify with counsel].**
- **Data minimisation:** birthday stores month and day (year optional, stored as a DATE with a placeholder year when unknown). Do not store anything sensitive beyond what is needed.
- **Logging:** the logger (pino) must not log message bodies or phone numbers at info level. Check the existing `logger.warn({ err, ... })` calls do not include phones.
- **Retention:** per §5.6.

### 12.3 Delivery integrity
- **Duplicate prevention:** unique `dedupe_key` per customer and kind, `Idempotency-Key` on launch, and the advisory lock on the tick.
- **Failure handling:** classification and retry rules as in §9.4. No retry of permanent failures. No infinite loops.
- **Cost control:** per-business daily and monthly limits, trial limit (25/day) retained, estimate before launch, a global kill switch (`ENGAGEMENT_ENABLED` env) for Vittam to stop all sends instantly.
- **Provider outage:** circuit breaker, so after N consecutive failures the queue pauses 15 minutes instead of burning attempts.

### 12.4 Roles and permissions

| Capability | Owner | Cashier | Server | Kitchen |
|---|---|---|---|---|
| Manage campaigns, automations, templates, segments, settings | Yes | No | No | No |
| View customer profile and analytics | Yes | No (basic: name, tier, points at billing only) | No | No |
| Look up points, redeem at billing | Yes | Yes | No | No |
| Capture birthday and consent at billing | Yes | Yes | Yes (QR/dine-in if they bill) | No |
| Adjust points manually | Yes | No | No | No |
| Export customer data | Yes | No | No | No |
Per-staff toggles would sit beside the existing `staff_can_edit_price` (migration 076) pattern if finer control is wanted. Cashier endpoints use a new `ownerOrCashier` guard, defined next to `cashierOrOwner` in `bills.js`, and return the minimum fields (never phone lists).

### 12.5 Application security
- Parameterised SQL only. Rule compiler is whitelist-based (no field names or operators from the client reach SQL).
- Tenant isolation as in §5.5.
- Template rendering escapes and length-limits user text. No HTML in WhatsApp. Email templates are sanitised.
- Webhooks verify signature and replay-protect with event ids. Internal tick uses a constant-time key compare.
- Rate limits: new `engagementLimiter` for reads, `whatsappLimiter` for sends, tighter on `test` sends (5 per hour).
- Audit log for money and consent: adjust, redeem override, settings, consent change, export, campaign launch and cancel.
- Secrets only in `.env`; per-business provider credentials are not stored (the sender is Vittam's).
- An abuse guard against bulk spam by throwaway trial accounts: trials keep the 25/day limit and cannot use automations or recurring campaigns.

---

## 13. Implementation Phases

The estimates are rough, for one backend and one Flutter engineer, and exclude WhatsApp template approval wait time.

### Phase 0: Decisions and groundwork (about 1 week, no product code)
Resolve §15.3. Confirm the scheduler host. Decide the consent text with counsel. Start Meta template submissions (they have a lead time). Benchmark the metrics query against the largest real business.
**Done when:** decisions recorded in this file, templates submitted, benchmark number noted.

### Phase 1: Foundation, profile and loyalty core (MVP, about 4 weeks)
- **Features:** customer profile fields and consent, profile API and screen, loyalty settings, earn on all finalize paths, redeem at billing, void/return reversal, ledger, points on receipt, loyalty settings screen, tiers (basic).
- **Frontend:** profile screen and tabs, birthday/anniversary/consent fields in the billing dialog, redeem control and balance chip in billing, loyalty settings screen, receipt line, l10n (en, mr), offline redeem reconciliation.
- **Backend:** `loyalty.js`, `customerInsights.js`, `customerMetrics.js`, routes for profile, consent, loyalty, `ownerOrCashier` guard, hooks in 5 finalize paths and void/return, catch-up sweep, audit events.
- **Database:** 087, 088, 091 (`customer_metrics` and entitlements), audit CHECK extension. Backfill `customer_metrics` and consent as `unknown` for all existing customers.
- **APIs:** profile, consent, loyalty (settings, tiers, lookup, ledger, adjust, summary), bill `redeem_points` and `loyalty` response.
- **Dependencies:** §15.3 Q1 to Q3 answered, careful read of discount and GST code.
- **Testing:** §14.2 loyalty block and billing regression (all existing `bills`, `split_payments`, `credit`, `returns` tests must pass untouched).
- **Done when:** a bill earns exactly once (including retried and offline replays), redemption reduces payable with GST and reports reconciling to the paisa, void and return reverse, balance equals ledger sum, cashier can redeem and cannot see customer lists, feature flag off restores today's behaviour.

### Phase 2: Messaging core, templates, segments and manual campaigns (MVP, about 4 weeks)
- **Features:** templates, segments (system and saved), campaign builder with audience reasons, estimate, test send, run now and schedule once, queue with caps, retries, failure classification, campaign report (sent, failed, converted, revenue), extended Customers list filters, scheduler tick.
- **Frontend:** Segments, Templates, Campaigns list, Campaign Builder, Campaign Report, Overview (basic), Customers segment chips.
- **Backend:** `segments.js`, `templates.js`, `messaging/` adapters (SMSala wrapper, Meta wrapper), `messageQueue.js`, `campaigns.js`, `engagementTick.js`, `/internal/engagement/tick`, `campaign_stats`, `ENGAGEMENT_ENABLED` kill switch.
- **Database:** 089, plus `customer_events` from 090.
- **APIs:** segments, templates, settings, campaigns (all), internal tick.
- **Dependencies:** Phase 1 consent; scheduler host; Meta templates if the Meta channel is used.
- **Testing:** §14.2 campaign and queue blocks.
- **Done when:** a scheduled campaign runs on time unattended, never double-sends when the tick fires twice, honours caps, consent and opt-out, a restart mid-send resumes cleanly, the report matches the log, legacy `POST /customers/message` still works.

### Phase 3: Core automations (MVP, about 3 weeks)
- **Features:** the system automations: birthday, anniversary, welcome, second visit, inactive recovery (30/60/90 and cadence), points expiry reminder; staff push for birthday guest; frequency caps and priorities; activity log; preview-before-enable.
- **Frontend:** Automations screen, per-automation settings, activity view, tables-screen birthday card.
- **Backend:** `automations.js`, event processing, nightly `expireDue` and tier recalculation, FCM preference.
- **Database:** 090 (remaining), no workflow tables yet.
- **APIs:** automations (list, update, preview), activity.
- **Dependencies:** Phases 1 and 2, approved templates for the chosen channel.
- **Testing:** §14.2 automation block with a fixed `now`.
- **Done when:** with a seeded business each automation fires exactly once per key, on the right date, to eligible customers only, and never to ineligible ones; two ticks send nothing extra; the "why not" is visible for any customer.

### Phase 4: Analytics, rewards, workflow builder and delivery tracking (Advanced, about 5 weeks)
- **Features:** analytics screens (retention, repeat rate, CLV, cohorts, loyalty liability, campaign funnel), reward catalogue and redemption, recurring campaigns, workflow builder with branching and waits, delivery/read/reply tracking via webhooks, favourite food and yearly reminders, favourite-table invitations, template approval tracking.
- **Frontend:** Reports, Rewards, Workflow Builder, recurring schedule UI, delivery columns.
- **Backend:** analytics queries (rollups in `customer_metrics` and `campaign_stats`), workflow engine, `/webhooks/*`, rewards.
- **Database:** `automation_steps`, `automation_enrollments`, `loyalty_rewards`, `loyalty_redemptions`, `message_events`.
- **Dependencies:** Meta webhook configuration, provider webhook support.
- **Testing:** workflow simulation tests, webhook signature tests, analytics against fixtures with hand-calculated expected values.
- **Done when:** funnel numbers reconcile to message events, cohort retention matches a manual calculation, a published workflow runs, versions and exits correctly.

### Phase 5: Channels, referrals, feedback and AI (Advanced, about 4 weeks)
- **Features:** SMS and email, referrals, feedback capture, STOP/YES inbound handling, AI-drafted templates, a likely-to-return score, data export and erasure tooling.
- **Dependencies:** DLT registration, email provider and domain, legal review.
- **Done when:** each channel passes the same queue contract tests; referral points credit once per qualifying first bill; erasure removes personal data and keeps financial totals.

**MVP = Phases 0 to 3 (about 12 weeks).** Everything else is advanced.

---

## 14. Testing Strategy

Follow the existing patterns: Jest with a mocked DB for routes (`tests/routes`), pure unit tests (`tests/unit`), `tests/setup.js`, Flutter tests under `frontend/test`. Coverage thresholds in `package.json` are low (25% lines); set stricter per-file thresholds for `loyalty.js`, `messageQueue.js`, `segments.js`, `automations.js`, `templates.js` (aim 90%).

### 14.1 Unit (pure)
`pointsForBill` (rounding, bases, tier multiplier, ₹0, huge values), FIFO expiry, `canonicalPhone` interaction, `cadence` (needs ≥3 visits, even/odd medians), `classify`, favourite item and table rules, template renderer (unknown placeholder, 500-character limit, commas for SMSala, newlines for Meta), `segments` compiler (whitelist, injection strings, depth limit), birthday date maths (Feb 29, year rollover, IST day boundary, 7-day lookahead across month end), dedupe-key builders, frequency-cap and priority logic, retry/backoff schedule.

### 14.2 Integration (routes, mocked DB or test DB)
- **Loyalty/billing:** earn once on retry and offline replay; earn on each of the 5 finalize paths; credit bill earns only on collection; redeem clamps to balance, to `max_redeem_pct`, to payable; two concurrent redemptions cannot overspend; redemption plus GST plus round-off totals agree with reports; void and return reverse; flag off means bills identical to today (**golden test comparing bill totals before and after the change**).
- **Tenant isolation:** for every new route, a token for business A cannot read or write business B's customer, campaign, template, segment or ledger (expect 404).
- **Authorisation:** cashier, server and kitchen get 403 on owner routes; cashier can lookup and redeem only; `customers_disabled` returns 403 on every new route.
- **Campaigns:** audience exclusions counted correctly; launch twice is idempotent; cap overflow splits across days; cancel stops sending; paused campaign sends nothing; crash recovery of `sending` rows.
- **Automations:** fixed-clock tests per workflow in §10, including the "does not fire" cases (no consent, opted out, over frequency, already sent, no visits in a year).
- **Tick:** two simultaneous ticks (lock), time-budget exit, error in one business does not stop others.
- **Webhooks:** valid and invalid signature, duplicate event id, out-of-order events.
- **Migrations:** each applies on a copy of production-shaped data, is re-runnable (idempotent), and its rollback restores the previous schema. Backfill row counts checked.

### 14.3 Performance
Seed 100k customers and 2M bills for one business and 50 businesses of 5k customers: `refreshMetrics`, segment count, campaign launch and the tick must finish inside the time budget. Check query plans (no scans on `bills` without `business_id`). Billing endpoint latency with and without loyalty must differ by less than 20 ms at p95.

### 14.4 Flutter
Widget tests for profile, redeem control (clamped amount shown, offline), campaign builder validation, segment builder, loading/empty/error states, role-restricted views, l10n key coverage (every new key in both `.arb` files). Golden or screenshot checks on phone and desktop widths.

### 14.5 Manual / pre-launch
Real-device test of the consent flow, send to a test WhatsApp number on each provider, a staged rollout to 3 friendly businesses with automations on and daily review of `automation_runs`, a rollback drill (feature flag off, then migration rollback on staging).

---

## 15. Risks and Dependencies

### 15.1 Risks

| # | Risk | Likelihood / impact | Mitigation |
|---|---|---|---|
| R1 | **Redemption corrupts bill totals, GST or reports** | Med / Very high | Read the discount code first; golden tests; per-business flag; apply through the existing `discount_amount`; staged rollout |
| R2 | **Shared WhatsApp number flagged or banned** | Med / Very high | Consent gating, defaults off, caps, STOP, per-business pause thresholds, quality monitoring; consider per-business numbers later |
| R3 | **Spam and consent non-compliance (DPDP, WhatsApp policy)** | Med / High | Consent model, audit, legal review before launch |
| R4 | **Scheduler does not run on IIS** | Med / High | External trigger, visible health check, lock, idempotent runs |
| R5 | **Message cost overrun** | Med / Med | Estimate, caps, monthly limit, kill switch, cost reporting |
| R6 | **Duplicate or missed points on offline replay or odd finalize path** | Med / High | Unique index, catch-up sweep, reconciliation report |
| R7 | **Performance of nightly scans and segments** | Med / Med | `customer_metrics`, batching, indexes, benchmark in Phase 0 |
| R8 | **Template approval delays or rejection** | High / Med | Submit early; keep SMSala free-text path; design copy to Meta guidelines |
| R9 | **Owners over-discount (200 pts/₹1,000 at ₹1 each is a 20% rebate)** | Med / Med | Show effective rebate and warn; sensible defaults; max redeem % |
| R10 | **Sparse data: few customers have birthdays, consent or enough visits** | High / Med | Capture at billing, show coverage ("34% have a birthday"), fallbacks for cadence |
| R11 | **Scope: customers_screen.dart grows past maintainable** | High / Low | New screens in a subfolder, shared widgets |
| R12 | **Multi-instance or restart mid-run** | Low / Med | App lock, recovery of `sending` rows |
| R13 | **Existing installed apps** do not send new fields | Certain / Low | All new request fields optional; server defaults; old apps keep working (as `upsertCustomer` already assumes) |
| R14 | **Attribution mistaken for causation** | Med / Low | Label as "bills within N days"; control-group option later |
| R15 | **Backfill gives no history for points** | Certain / Low | Offer a one-time historic credit as an owner decision |

### 15.2 Dependencies
Phase 1 is a prerequisite for 2 and 3 (consent and metrics). Meta templates and webhook setup gate the Meta channel. DLT and email domain gate Phase 5. Legal text gates launch. The scheduler host gates Phase 2.

### 15.3 Open decisions (need an answer before the phase noted)

| # | Question | Needed by | My recommendation |
|---|---|---|---|
| 1 | Points economics: what is one point worth? Per-business configurable? | Phase 1 | Configurable, default 200 per ₹1,000 and ₹1 per point, with an effective-rebate warning |
| 2 | Earn base: grand total, pre-tax subtotal, or amount paid? Do redeemed amounts earn? | Phase 1 | Amount paid excluding tax and charges; redeemed amount does not earn |
| 3 | Do points expire by default? What happens when a bill with spent points is voided (negative balance)? | Phase 1 | No expiry by default (owner can set). Allow a negative balance that later earns offset |
| 4 | Consent policy: unticked checkbox at billing, with `unknown` blocking marketing? Existing customers? | Phase 1 | Yes. Existing customers stay `unknown` until they consent or the owner confirms in bulk with a declaration |
| 5 | Where is production hosted (IIS on a VM, Azure App Service) and can it call an external scheduler? | Phase 2 | External trigger every 5 min |
| 6 | Which channel for automations at launch: SMSala free text, or Meta templates? | Phase 2 | Start with SMSala for campaigns, add Meta for automations as templates are approved |
| 7 | Business types: retail also gets points and messaging, table features restaurant-only? | Phase 1 | Yes |
| 8 | Is a "held table" a message and a staff alert, or a real reservation? | Phase 3 | Message and staff alert. A reservation engine is a separate project |
| 9 | Who pays for messages: included in the plan, or metered per business? | Phase 2 | Included up to `monthly_message_limit`, then admin-extendable |
| 10 | "AI": is rule-based smart segmentation enough for v1? | Phase 5 | Yes. Claude-drafted templates later |
| 11 | Are all businesses in India (IST, +91)? | Phase 2 | Assume yes |
| 12 | Is scale-out (more than one server instance) planned? | Phase 2 | Lock makes it safe either way |

---

## 16. Future Enhancements

Real table reservation and booking module with deposit and reminders; a web back-office console; per-business WhatsApp numbers (embedded signup) so one shop cannot harm another; two-way WhatsApp conversations and a shared inbox; feedback and review requests with routing of low scores to the owner; coupon codes and QR-redeemable offers; gift cards and wallet credit; membership paid tiers; multi-outlet loyalty across branches of one owner; predictive churn and next-best-offer models; A/B testing and holdout groups to measure true campaign lift; birthday and anniversary capture through a WhatsApp reply flow; Google review and Instagram links in messages; integration with delivery platforms; data warehouse export; WhatsApp catalog and order links in campaigns; dynamic segments by item affinity.

---

## 17. Final Implementation Checklist

### 17.1 Requirement traceability (summary)
A → FR-A1..A8 · §4.1, §7.3 screens 2,3 · phases 1 to 4. B → FR-B1..B9 · §4.2, §8.1, 8.2 · phases 1, 4, 5. C and D → §10 · phases 3, 4. E → §9 · phases 2, 4, 5. F → screens 1, 11 · phases 2, 4. DB → §5. Backend → §6. UI → §7. Workflows → §10. Roadmap → §13. Considerations → §12, §15.

### 17.2 Pre-start
- [ ] Review and approve this plan; answer §15.3 questions 1 to 7
- [ ] Confirm production host and scheduler mechanism
- [ ] Legal review of consent text and privacy policy updates
- [ ] Submit Meta templates (birthday, anniversary, miss-you, points expiry, welcome, new item, campaign)
- [ ] Verify with SMSala: SMS support, delivery webhooks, template rules
- [ ] Benchmark metrics queries on the largest real data
- [ ] Read `bills.js` discount and GST handling end to end (R1)
- [ ] Check `audit_logs` `event_type` CHECK constraint

### 17.3 Phase 1
- [ ] Migrations 087, 088, 091 with rollbacks; tested on production-shaped data
- [ ] `loyalty.js` with unit tests; earn hooked into 5 finalize paths; void/return reversal; catch-up sweep
- [ ] Redemption inside the bill transaction; golden total tests; feature flag
- [ ] Profile and loyalty routes, `ownerOrCashier` guard, audit events, entitlement flags in admin
- [ ] Flutter: profile, loyalty settings, billing redeem and consent UI, receipt line, offline reconciliation, en and mr strings
- [ ] Tenant-isolation and role tests for every route; billing regression suite green

### 17.4 Phase 2
- [ ] Migration 089 (+ `customer_events`); queue, adapters, caps, retries, crash recovery
- [ ] `/internal/engagement/tick` with key, lock, time budget; external trigger configured; health check
- [ ] Templates, segments, campaigns and report APIs; kill switch
- [ ] Flutter: Segments, Templates, Campaigns, Builder, Report, Overview
- [ ] Idempotency, cap overflow, cancel/pause, double-tick tests

### 17.5 Phase 3
- [ ] Six to eight system automations behind per-business toggles (default off)
- [ ] Nightly metrics refresh, expiry, tier recalculation
- [ ] Preview and "why not" tools; activity log; staff birthday push
- [ ] Fixed-clock tests for each workflow, including negative cases
- [ ] Pilot with 3 businesses; review `automation_runs` daily for one week

### 17.6 Phases 4 and 5
- [ ] Analytics, rewards, recurring campaigns, workflow builder, webhooks, delivery funnel
- [ ] SMS, email, referrals, feedback, STOP/YES handling, erasure and export, AI drafting

### 17.7 Release gates (every phase)
- [ ] All existing backend and Flutter tests pass unchanged
- [ ] New code has the agreed coverage; migrations idempotent with working rollback
- [ ] No new dependency without sign-off
- [ ] Version bump in `pubspec.yaml`; admin docs and `docs/legal` updated
- [ ] Staged rollout and a tested way to switch the feature off per business
