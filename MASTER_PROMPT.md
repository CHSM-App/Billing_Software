# Master Prompt — Engineering Standards

> Paste this whole file to an AI coding agent (or hand it to a developer) at the
> start of a new project, or when bringing an existing project up to standard.
> It is distilled from a production billing system (Node/Express + MSSQL
> backend, Flutter app, React landing page). The **principles** apply to any
> stack; the **examples** show how they were done there — translate them to the
> stack you are actually using.

---

## How to use this prompt

You are working on **[PROJECT NAME]** — [one-line description]. Stack:
**[backend / database / frontend / hosting]**.

1. Read the existing code first. Do not rewrite working code just to match this
   document; apply it to new code and to code you are already changing.
2. Work through the 11 sections below. For an existing project, start with an
   audit: for each rule, mark it **done / partial / missing**, then propose the
   fixes in priority order (security → data integrity → tests → the rest).
3. Keep changes small and reviewable. One concern per commit.
4. When a rule does not fit this project, say so in one line and skip it —
   do not add machinery for a need that does not exist yet.
5. Apply the "Known pitfalls" section at the end from day one; they are the
   mistakes the source project made and had to fix later.
6. Follow "Core principle: avoid unnecessary code" (next section) above every
   other rule. The standards below say **what must be true**; they are not a
   licence to build frameworks.

---

## Core principle: avoid unnecessary code

The best code is the code never written. Every line is something to read,
test, secure and maintain. Before writing anything, stop at the first step
that works:

1. **Does this need to exist at all?** If the need is speculative ("we might
   want…"), skip it and say so in one line. Build it when the need is real.
2. **Does the codebase already have it?** Search for an existing helper,
   module, type or pattern and reuse it. Re-implementing something that lives
   a few files away is the most common waste.
3. **Does the language's standard library do it?** Use it.
4. **Does the platform do it?** Database constraint over app code, native
   input over a widget library, CSS over JavaScript, HTTP status codes over
   custom error envelopes.
5. **Does an already-installed dependency do it?** Use it. Do not add a new
   package for what a few lines can do.
6. **Only then** write the minimum code that works.

Rules that follow from this:

- **No speculative abstractions:** no interface with one implementation, no
  factory for one product, no plugin system for one plugin, no config option
  for a value that never changes, no generic repository wrapping a DB driver
  that is already simple.
- **No scaffolding "for later":** no empty folders, placeholder classes, unused
  parameters, feature flags for features that do not exist, or commented-out
  code. Version control remembers deleted code.
- **Deletion over addition.** When fixing or changing something, look for code
  that can be removed. Remove dead code, unused dependencies and unused
  endpoints when you find them.
- **Boring over clever.** Plain loops and plain SQL beat clever one-liners
  someone must decode at 3am.
- **Fix bugs at the root, once.** Before patching, find every caller of the
  function involved. One guard in the shared function is smaller and more
  correct than a guard in each caller.
- **Few files, short diffs** — but only after understanding the problem fully.
  The smallest change in the wrong place is a second bug.
- **Mark deliberate shortcuts** that have a known ceiling with a tagged comment
  (see §10) instead of building the scalable version up front.
- **Tests too:** one focused test for each non-trivial piece of logic (a
  branch, a loop, money, security). No test suites for trivial getters.
- **Never cut these to save code:** input validation at trust boundaries,
  error handling that prevents data loss, security checks, accessibility
  basics, anything explicitly required.

---

## 1. Repository and project structure

- Separate top-level folders per deployable: `backend/`, `frontend/` (or
  `app/`), `landing/` (marketing site), `deploy/` (release scripts), `docs/`,
  `.github/workflows/`.
- **Backend:** one route/controller file per resource, mounted under its own
  prefix (`/api/bills`, `/api/items`). Domain logic (money, numbering, stock,
  tax, dates, validation) lives in small single-purpose modules **outside** the
  route files so it can be unit-tested without HTTP.
- **Add a service layer from the start:** routes parse input, check permissions
  and call services; services hold business rules and transactions. Keep any
  single file under ~800 lines — split by sub-feature before it grows past that.
- **Frontend:** `models/`, `providers/` (state), `services/` (I/O, printing,
  exports, storage), `screens/`, `widgets/`, `utils/`, `theme/`, `l10n/`,
  `core/` for cross-cutting app infrastructure (startup, update, config).
- `.gitignore` excludes every secret, each with a comment: `.env*` (but commit
  `.env.example`), signing keys, keystores, `key.properties`, service-account
  JSON, Firebase config files, provisioning profiles, build output.
- **Commit lockfiles** (`package-lock.json`, `pubspec.lock` for apps) and install
  with `npm ci` / exact resolution in CI.
- Every pinned or overridden dependency carries a comment saying **why** it is
  pinned and when the pin can be lifted.
- Commit a `.env.example` listing every variable with a placeholder value and a
  one-line description.

## 2. Backend startup and configuration

- At boot, validate all required env vars and list every missing one in a
  single error message.
- Validate `NODE_ENV` (or equivalent) against an allowed set
  (`development | production | test`).
- Reject weak secrets: known defaults (`secret`, `changeme`, …) and anything
  shorter than 32 characters.
- **Fail closed in production:** missing or weak config → refuse to start
  (`process.exit(1)`). Dev/test only warn.
- Make proxy trust (`trust proxy` hop count) configurable and document what
  breaks if it is wrong (all clients share one rate-limit bucket if too low;
  clients can forge their IP if too high).
- Middleware order is deliberate and commented:
  security headers → canonical-host redirect → static files → CORS → request
  logging → body parser (per-route size limits) → health check (own limiter) →
  global rate limiter → routes → JSON error handler → 404.
- Raise body-size limits only on the specific routes that need them (e.g. a
  5 MB spreadsheet import); everything else keeps the small default.
- API paths return JSON errors and a JSON 404; page paths return a real 404
  page with status 404 — never `index.html` with 200 (soft 404).
- Put DB/connection config in **one** module and import it everywhere
  (server, migration runner, seed scripts). Never copy it.

## 3. Security

**Authentication and sessions**
- Hash PINs/passwords with bcrypt (cost ≥ 10) or argon2.
- **No account enumeration:** an unknown user gets the same response as a wrong
  password, after running the same hash comparison against a dummy hash so
  timing does not leak either.
- **Lockout:** count failures per account, lock with escalating duration, return
  423 + `Retry-After`, audit-log the lock. Never return "attempts remaining".
- Short-lived access tokens (hours) and long-lived refresh tokens (weeks), each
  signed with its **own** secret.
- Store refresh tokens **only as SHA-256 hashes**, grouped into token families
  (one family per login) so a whole family can be revoked.
- **Check live account state on every request:** active flag, current role,
  `sessions_valid_after`, subscription status. A disabled or demoted user, or a
  PIN reset, must take effect within a minute, not when the JWT expires. Cache
  that lookup briefly (~60 s) so it costs nothing on the hot path.
- A password/PIN reset sets `sessions_valid_after = now` and revokes refresh
  tokens ("log out everywhere").
- **Customer tokens and staff tokens never overlap.** Sign public/customer tokens
  with a separate key per kind, derived via HMAC from the main secret, **and**
  reject any token carrying a `typ` claim where a staff token is required. Keep
  both checks — each covers a mistake the other might miss.
- Business gates (expired subscription) block **writes only**. Reads and exports
  keep working; an offline sale made while the account was paid is still
  accepted. Return a readable `error` plus a machine `code`.

**Authorization and multi-tenancy**
- The tenant id (`business_id`) **always** comes from the verified token, never
  from the request body, query or path. Every query filters on it.
- Role checks go through one middleware (`requireRole('owner')`), not
  copy-pasted `if` statements.

**Input and injection**
- 100% parameterised SQL with explicit types. Never concatenate user input into
  a query, including `ORDER BY` / column names (use allowlists).
- A shared validation module returns an error string or `null`, so routes can
  chain checks: reject `NaN`/`Infinity`, enforce DECIMAL precision limits,
  enforce text length (drivers silently truncate), validate enums and array
  sizes.
- Validators that exist on both client and server mirror each other, with a
  comment in each pointing at the other.
- File-serving routes accept only an allowlisted folder and a strict filename
  pattern (`^<uuid>\.jpg$`) so no path can escape the upload directory.
- Accept a client-sent request id only if it matches `^[\w-]{1,64}$`;
  otherwise generate one.

**HTTP hardening**
- Headers on every response: `X-Content-Type-Options: nosniff`,
  `X-Frame-Options: SAMEORIGIN`, `Referrer-Policy:
  strict-origin-when-cross-origin`, HSTS in production, a Content-Security-
  Policy (move inline scripts to files so a strict CSP is possible). Disable
  `x-powered-by`.
- CORS: exact origin allowlist from config; reject `*`; validate each origin is a
  full http(s) URL at startup.
- **Rate limiters per purpose**, not one blanket limit: login, failed-login per
  IP, OTP send, OTP verify, OTP per phone per day, register, token refresh,
  paid outbound messages (WhatsApp/SMS), PDF generation, admin login, demo,
  AI/scan endpoints.
  - Key signed-in traffic by **user id** (users behind one shop IP must not
    share a budget); key anonymous traffic by IP, with IPv6 grouped to a /56.
  - The global limit is a backstop against runaway loops, set far above real
    use — never throttle the core workflow (a cashier mid-sale).
  - The health endpoint gets its **own** limiter so a rate-limited client can
    still detect it is online.
  - 429 responses include `Retry-After` and a readable `error`.
- Redact `Authorization`, passwords/PINs and refresh tokens from logs.
- Turn every finding of a security review into a regression test, one test block
  per finding, named after it.

## 4. Data integrity

- Every multi-statement write runs in a transaction with an explicit rollback in
  the error path. Side tables that must stay consistent (audit, stock ledger)
  write through the **same** transaction.
- Use row locks where concurrent writers race (`UPDLOCK, HOLDLOCK` in MSSQL /
  `SELECT … FOR UPDATE` in Postgres): sequence numbers, stock decrements, credit
  payments, upserts. Lock the **parent** row (e.g. the business) for sequences
  rather than child rows, to avoid deadlocks — and comment why.
- **Idempotent creates:** the client sends a UUID (`client_bill_id`); a repeat
  with the same id returns the existing record with **200** (not 201). Offline
  retries must never create duplicates. Back it with a unique index on
  `(tenant_id, client_id)`.
- Validate client-supplied timestamps (offline sale times) against a clock-skew
  window and a maximum age; fall back to server time rather than rejecting a
  record the user has already acted on (printed, handed over).
- **Money:** one documented rounding model (e.g. round half up on the final
  payable only, never on intermediate subtotals). Keep tax-inclusive → net
  conversion at full precision. Put it in one module per side (server + client)
  with identical rules and tests for both. Store money as DECIMAL, never float.
- **Append-only logs:**
  - Audit log: insert-only, never throws, never blocks the main operation,
    snapshots human-readable labels (bill number, item name) so entries stay
    readable after renames and deletes; a CHECK constraint limits event types.
  - Ledger for any running balance (stock, credit): one signed row per change,
    so the balance on any past date can be rebuilt. Use the business's own
    "day" (e.g. a day-end hour for late-night shops) for dating.
- Database constraints back the app's rules: foreign keys, unique constraints,
  CHECK constraints, NOT NULL. Full schema and migration rules: §11.

## 5. Resilience

- The DB connection reconnects on demand: concurrent callers share one in-flight
  connect attempt; a failed attempt does not stay failed forever.
- Throttle repeated identical errors in logs (log the first, then one summary
  line per minute with a suppressed count).
- Health endpoint runs a trivial query and returns **503** when the database is
  down; include pool stats when healthy.
- Decide fail-open vs fail-closed per check, deliberately, and write the
  reasoning in a comment. (Example: a live account-state lookup falls back to
  the last known state on a DB error, because failing closed would log out every
  device during a DB blip.)
- **Side effects never block the core transaction:** notifications, messaging,
  warranty/loyalty records, audit writes are best-effort, run after commit,
  catch their own errors and log them.
- Process handlers: log unhandled promise rejections; on an uncaught exception,
  log fatal and exit (state is unknown) so the supervisor restarts cleanly.
- External calls have timeouts.

## 6. Logging and tracing

- Structured JSON logging (Pino or equivalent): pretty in development, JSON to
  stdout plus daily-rotated files (30-day retention) in production, silent in
  tests.
- Every log line written during a request carries its `req_id` (via
  `AsyncLocalStorage` or the platform's equivalent), so all lines for one
  request can be joined.
- Request log level follows the outcome: 5xx → error, 4xx → warn, else info.
  Skip health-check pings.
- Attach `user_id` and `tenant_id` to request logs.
- Use a consistent `message` key so log aggregators read it without config.
- Add error monitoring/alerting (Sentry or similar) for production 5xx and
  crashes — log files alone are not monitoring.

## 7. Frontend / client app

- **One state-management approach**, used consistently (e.g. Riverpod with the
  current `Notifier`/`AsyncNotifier` API — don't mix old and new styles). Use
  selective watching (`select`) to avoid needless rebuilds.
- Platform-specific code behind conditional imports/exports with a stub for the
  other platforms (native vs web: storage, printing, file system, FFI).
- **One API client module:**
  - a timeout on every request (default ~15 s; longer only where documented);
  - distinct exception types for "server rejected" (`ApiException`, with status
    and server message) vs "could not reach server" (`NetworkException`);
  - reads the server's readable `error` field for UI messages;
  - auto-refreshes the access token on 401 and retries once; concurrent 401s
    **share one in-flight refresh** so two refreshes never race;
  - only an explicit 401/403 from the refresh endpoint means "session over";
    network errors and 5xx are transient and never log the user out.
- **Offline-first** (if the app must work without internet):
  - local SQLite with a schema version and an `onUpgrade` migration path;
    batch writes in transactions;
  - a sync service that never runs twice concurrently and never throws, and
    classifies responses: 200/201 → done; 409/other 4xx → conflict that needs a
    human (no retry loop); network/5xx → retry later;
  - a conflict-resolution screen for the 4xx cases.
- **Secure storage:** tokens in OS-backed secure storage (Keystore / Keychain /
  DPAPI); non-sensitive preferences in plain preferences. Run all secure-storage
  calls through a single serial queue (concurrent writes can corrupt the store
  on some platforms) and keep a backup to restore from if the app is killed
  mid-write. Clear session data on logout.
- **Localisation from day one:** ARB/i18n files per language, generated
  accessors, a short helper (`context.l10n`). No hard-coded user-facing strings
  in new code.
- A theme module for colors, typography and spacing; widgets read from the
  theme rather than hard-coding values.
- Small, tested utilities for anything with rules (money, formatting, number to
  words, version comparison).
- App update path: remote config with forced vs optional update, version
  compared with a proper semver parser.

## 8. Testing

- **Backend unit tests** for every domain module (money, numbering, tax, dates,
  validation, auth helpers).
- **Backend route tests** (Supertest or equivalent) for every route: happy path,
  validation errors, auth/role failures, tenant isolation.
- **Integration tests against a real database** (container in CI) for the core
  flows — create, finalize, void/return, migrations up and down. Mocked-DB
  tests alone cannot catch a wrong column, JOIN or migration.
- A reusable DB mock helper for route tests; reset mocks fully between tests
  (`mockReset`, not `mockClear`) so one failure cannot cascade.
- Test setup **forces all external services off** (messaging, push, payment,
  AI) regardless of a developer's local `.env`.
- Client tests across models, providers/state, services, screens and widgets;
  golden-image tests for custom-drawn visuals.
- **Every bug fix leaves a regression test** that fails without the fix.
- Enforce a coverage threshold in CI that covers domain modules, not just
  routes, and raise it over time (aim ≥ 60% lines).

## 9. CI/CD

- CI on every push to every branch: backend tests, client tests, **lint and
  static analysis** (`eslint`, `flutter analyze`), coverage reports uploaded as
  artifacts.
- Toolchain versions (Node, Flutter, Java) pinned in one env var per workflow,
  with a comment naming the other places that must match.
- Releases are triggered by version tags (`v*`). Order jobs with `needs` so
  dependent artifacts exist before anything links to them (e.g. desktop
  installer → website sync → mobile builds).
- The version lives in **one** file (e.g. `pubspec.yaml` / `package.json`); the
  release job verifies the tag matches it.
- Store deploys are **manual** (`workflow_dispatch`) with dry-run on by default,
  plus explicit choices for track, update priority and staged-rollout fraction.
- Secrets reach scripts through `env:` (not inline `${{ }}` in shell commands);
  strip whitespace from base64 secrets before decoding; delete every secret
  file in a cleanup step with `if: always()`.
- Shared build steps live in a reusable workflow (`workflow_call`) that can also
  be run manually; manual desktop/beta releases default to pre-release.
- Production installs runtime dependencies only (`npm ci --omit=dev`).

## 10. Documentation and process

- **Comments explain why, not what.** When code exists because of an incident,
  name the incident (what broke, for whom) so nobody "simplifies" it back.
- Mark deliberate shortcuts with a tagged comment (e.g. `ponytail:` or
  `LIMIT:`) naming the ceiling and the upgrade path: *"in-process cache —
  assumes one server process; move to Redis if we scale out."*
- **Reversible experiments:** for each UI/feature experiment, keep
  `docs/experiments/<name>.md` (problem, flow, rules, decisions) and a
  `<name>.patch`, so any experiment can be reverted or re-applied.
- Each non-trivial feature has a short doc: purpose, flow, rules, edge cases.
- Legal/compliance docs (terms, privacy, pending legal decisions) live in
  `docs/legal/`.
- Security reviews are stored and each finding is linked to its regression
  test.
- Each deployable has a README with step-by-step local setup (install DB,
  create DB, configure `.env`, migrate, run, test).
- Public marketing pages are pre-rendered (SSR/prerender) for SEO, with a
  canonical-host 301 redirect, trailing-slash normalisation, and a real 404.
- Commits are small, one concern each, with messages in the form
  `type: summary` (`feat:`, `fix:`, `chore:`, `docs:`, `test:`).

## 11. Database design, schema and migrations

### 11.1 The approach we took

- **Relational database** (SQL Server in the source project; Postgres works the
  same way). Financial data needs transactions, constraints and joins — a
  document store is the wrong default.
- **Shared database, shared tables, tenant column.** Every business (tenant)
  lives in the same tables; every tenant-owned table has a `business_id`
  column and every query filters on it, taken from the verified token (§3).
  Simpler to run and migrate than a database per tenant; good up to many
  thousands of tenants.
- **The database enforces the rules it can.** Foreign keys, unique constraints,
  CHECK constraints, NOT NULL and defaults are the last line of defence when
  app code has a bug. Do not re-implement in app code what a constraint
  already guarantees.
- **Migrations are the only way the schema changes.** No manual edits on
  servers. Every change is a numbered forward file plus a rollback file,
  committed with the code that needs it.
- **Comments in SQL record history and intent:** which migration added a
  column, why a FK is `SET NULL` instead of `CASCADE`, what a JSON column's
  shape is and which module defines it.

### 11.2 Table structure rules

Every table follows the same shape:

```sql
CREATE TABLE bills (
    id                 UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    business_id        UNIQUEIDENTIFIER NOT NULL,          -- tenant
    bill_number        NVARCHAR(50)     NOT NULL,          -- human-facing number
    status             NVARCHAR(20)     NOT NULL DEFAULT 'finalized',
    total              DECIMAL(10,2)    NOT NULL,
    client_bill_id     NVARCHAR(36)     NULL,              -- idempotency key
    created_by_user_id UNIQUEIDENTIFIER NOT NULL,
    created_at         DATETIME2        NOT NULL DEFAULT GETUTCDATE(),

    CONSTRAINT FK_bills_business FOREIGN KEY (business_id)
        REFERENCES businesses (id) ON DELETE NO ACTION,
    CONSTRAINT UQ_bills_business_bill_number UNIQUE (business_id, bill_number),
    CONSTRAINT CK_bills_status CHECK (status IN ('draft', 'finalized', 'voided'))
);
CREATE INDEX IX_bills_business_id ON bills (business_id);
```

- **Primary keys:** UUIDs generated by the database (`NEWID()` /
  `gen_random_uuid()`). They are safe to expose in URLs, can't be guessed or
  counted, and let offline clients create ids without a round trip. Keep a
  separate human-readable number (`bill_number`) where people need one,
  unique **per tenant**: `UNIQUE (business_id, bill_number)`.
- **Naming:** `snake_case`, plural table names (`bills`, `bill_items`), foreign
  keys named `<thing>_id`, booleans named `is_*` / `*_enabled`. Name every
  constraint and index explicitly so migrations can drop them:
  `PK_`, `FK_<table>_<ref>`, `UQ_<table>_<cols>`, `CK_<table>_<rule>`,
  `IX_<table>_<cols>`, `DF_<table>_<col>`.
- **Types:**
  - money: `DECIMAL(10,2)` (or wider), never float; unit rates that are
    back-calculated (tax-inclusive → net) get extra decimals,
    `DECIMAL(12,4)`, so they don't drift;
  - percentages: `DECIMAL(5,2)`; quantities: `DECIMAL`, not INT, if fractional
    units (kg, litres) are possible;
  - text: Unicode (`NVARCHAR`) with a real length limit that matches the app's
    validation (§3) — `MAX` only for JSON or long free text;
  - timestamps: `DATETIME2` stored in **UTC** (`GETUTCDATE()`); convert to the
    shop's time zone only for display and for "business day" calculations;
  - dates without time (invoice date, expiry date): `DATE`.
- **Every table has `created_at`.** Add `updated_at` only where something reads
  it (sync, "last edited" display) — not by reflex.
- **Status columns:** short strings with a CHECK constraint listing the allowed
  values. Readable in queries and logs; the constraint stops typos.
- **Settings and feature switches:** a per-tenant on/off switch is a `BIT NOT
  NULL DEFAULT 0` column on the tenant table — off by default, so new features
  never change existing shops. A group of related display settings that the
  database never filters on can be one JSON column, with its shape and
  defaults defined in **one** code module referenced from the SQL comment.
- **Snapshots on financial records:** a bill line copies the item name, HSN
  code, tax rate and unit price at sale time. Renaming an item or changing its
  price must never change a past invoice. The live `item_id` is kept only as a
  link (`ON DELETE SET NULL`).
- **JSON columns** only for data that is read and written as a whole and never
  filtered or joined on (extra charges list, audit old/new values, settings).
  Anything you query by gets a real column or child table.

### 11.3 Relationships and delete behaviour

Decide `ON DELETE` per foreign key and comment the reason:

| Relationship | Rule | Why |
|---|---|---|
| Child owned by parent (bill → bill lines, price list → its rows) | `CASCADE` | The child has no meaning alone |
| Financial record → person/thing that may be removed (bill → staff user) | `NO ACTION` | Financial records must survive; block the delete or deactivate instead |
| Record → optional link (bill → table, bill line → item) | `SET NULL` | Keep the record, lose the link; snapshot columns keep it readable |

- **Soft delete with `is_active`** for master data that past records point to
  (items, variants, price lists, users). Lists filter `is_active = 1`; history
  keeps working. Hard delete only rows nothing references.
- **Financial records are never deleted or edited in place after finalising.**
  Use a status change (`voided`) or a new opposite record (return / credit
  note), and write an audit entry.
- Every foreign-key column gets an index (most databases do not create one
  automatically).

### 11.4 Indexes

- An index on `business_id` for every tenant table, and on every FK column.
- Composite indexes that match the real query, tenant first:
  `(business_id, created_at)` for date-range reports,
  `(business_id, client_bill_id)` for idempotency lookups.
- **Filtered/partial unique indexes** for "unique if present":
  `CREATE UNIQUE INDEX UQ_items_business_barcode ON items (business_id, barcode)
  WHERE barcode IS NOT NULL`.
- Add an index when a real query needs it (check the query plan), not in
  advance for every column.

### 11.5 Append-only history tables

- `audit_logs`: who, when, event type (CHECK-constrained list), entity id,
  human-readable label snapshot, old/new values as JSON. Insert-only.
- Ledgers (`stock_movements`, credit payments): one signed row per change;
  the live balance column stays for fast reads, the ledger lets any past
  balance be rebuilt and audited.
- Token and OTP logs store **hashes**, never raw secrets, plus expiry times.

### 11.6 Migrations

- **Files:** `NNN_short_name.sql` + `NNN_short_name_rollback.sql`, zero-padded,
  in one folder. A `create <name>` command scaffolds both from a template.
- **Runner commands:** `up [version]`, `down [version]` (bare `down` rolls back
  only the last one), `status`. A `schema_migrations` table records version,
  name, applied time and applied by. A migration is recorded only after all of
  it succeeds.
- **Header comment** on every migration: what it adds, why, which code module
  uses it, and anything non-obvious (e.g. "off by default", "keyed by bill, not
  bill line, because …").
- **Idempotent:** guard every statement (`IF COL_LENGTH(...) IS NULL`,
  `IF NOT EXISTS (SELECT 1 FROM sys.indexes …)`) so a half-applied migration
  can simply be re-run after a fix.
- **Pre-flight checks:** before adding a constraint, check existing data would
  satisfy it (orphan rows before a FK, duplicates before a UNIQUE) and raise a
  clear error instead of failing halfway.
- **Safe changes for live data:**
  - new columns are `NULL`, or `NOT NULL` with a named default;
  - rename = add new column → copy data → switch code → drop old column in a
    later migration;
  - data fixes (backfills, URL rewrites) are migrations too, so every
    environment gets them;
  - retiring a value (an old business type) migrates existing rows to the new
    value, then tightens the CHECK constraint.
- **Never edit a migration that has run anywhere.** Fix forward with a new one.
- **Rollback files really undo the change** (drop the named default
  constraint before dropping its column, etc.) and are tested at least once
  (`up` → `down` → `up`) before merging.
- **One logical change per migration**, shipped in the same commit as the
  code that uses it. Deploy order: run migrations first, then the new code;
  new code must not break if a migration is already applied, and old code must
  not break on the new schema (add, don't remove, in the same release).
- **Schema reference:** keep one up-to-date picture of the whole schema for
  readers — either generate it from the database after each migration (a
  script, committed) or treat the migrations folder as the only source.
  A hand-maintained `schema.sql` drifts (see pitfalls).

### 11.7 Offline client database (if the app works offline)

- A local SQLite database with its own schema version number and an
  `onUpgrade` step per version — same discipline as the server migrations.
- Local tables are a **cache and a queue**, not a second source of truth:
  cached master data (items, prices), pending writes (offline bills with their
  client-generated UUID), and drafts. The server stays authoritative.
- Write related rows in one local transaction.

---

## Known pitfalls (do these right from day one)

These were gaps in the source project — avoid them:

1. **Production DB TLS:** validate the server certificate in production
   (`trustServerCertificate: false`, or a pinned CA). Keep DB config in one
   module so copies cannot drift.
2. **Commit `.env.example`** — any error message that tells someone to copy it
   must point at a file that exists.
3. **Lint in CI** — static analysis runs on every push, not only in editors.
4. **Real coverage bar** — measure domain modules too, start ≥ 40%, ratchet up.
5. **CSP** — keep scripts out of inline `<script>` tags so a strict
   Content-Security-Policy is possible.
6. **File size** — split route/service files before they pass ~800 lines.
7. **Shared state across processes** — caches, rate-limit counters and socket
   registries kept in process memory break when a second process or server is
   added. Mark them with a limit comment and move them to a shared store
   (Redis or similar) before scaling out.
8. **API contract** — keep an OpenAPI spec (or shared types) for the
   client–server interface instead of relying on "mirrors X" comments.
9. **Schema reference drift** — the source project's hand-written `schema.sql`
   stopped being updated and now lacks most tables added by later migrations.
   Generate the reference from the database, or don't keep one.
10. **Ever-wider tenant table** — dozens of feature switches and settings piled
    onto `businesses` as columns. Keep switches the database filters on as
    columns; move pure display/app preferences into one JSON settings column
    (or a settings table) from the start.
11. **Missing CHECK constraints** — some status/role columns relied only on
    comments ("'owner' or 'cashier'"). Every enumerated column gets a CHECK.
12. **Tenant-first composite indexes** — a single-column `business_id` index
    does not serve date-range reports well; the source project had to add a
    `(business_id, <date>)` index on bills later. Add one for each table that
    reports filter by date, when the report is built.

---

## Deliverable expected from the agent

For a new project: scaffold the structure in §1, then implement §2–§6 in the
backend skeleton, the base schema and migration runner from §11, §7 in the
client skeleton, §8 test harnesses with one example test each, §9 workflows,
and §10 READMEs — reporting what was skipped and why. Apply the core principle
throughout: build only what the first real feature needs.

For an existing project: produce the done / partial / missing audit table for
all 11 sections, the core principle and the pitfalls, then fix items in
priority order, one commit per item, each with its test.
