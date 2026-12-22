-- Billing App Database Schema
-- Run this against the billing_db database (DB is selected via connection config)
-- For existing databases use migrations/001_add_foreign_keys.sql instead.

CREATE TABLE businesses (
    id               UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    name             NVARCHAR(200)    NOT NULL,
    business_type    NVARCHAR(50)     NOT NULL, -- 'retail', 'restaurant_with_tables'  (takeaway-only retired in migration 041; retail_warranty retired in migration 066)
    address          NVARCHAR(500)    NULL,
    phone            NVARCHAR(20)     NOT NULL,
    inventory_enabled    BIT          NOT NULL DEFAULT 0,
    warranty_enabled     BIT          NOT NULL DEFAULT 0,  -- retail-only warranty tracking feature (migration 066)
    has_barcode_scanner  BIT          NOT NULL DEFAULT 0,
    is_verified          BIT          NOT NULL DEFAULT 0,
    -- GST (added via migration 025) — optional, OFF by default.
    gst_enabled      BIT              NOT NULL DEFAULT 0,   -- master toggle for all GST UI/receipt
    -- Show items.item_no on the billing page as "(101) Masala Dosa" (migration 056).
    show_item_no     BIT              NOT NULL CONSTRAINT DF_businesses_show_item_no DEFAULT 0,
    -- Quotations feature opt-in (migration 068).
    quotations_enabled BIT            NOT NULL CONSTRAINT DF_businesses_quotations_enabled DEFAULT 0,
    default_sac_code NVARCHAR(10)     NULL,   -- bill-level fallback HSN/SAC (e.g. restaurant 9963)
    -- Extended profile fields (added via migration 005)
    gst_number       NVARCHAR(15)     NULL,   -- 15-char GSTIN
    pan_number       NVARCHAR(10)     NULL,   -- 10-char PAN
    email            NVARCHAR(200)    NULL,
    website          NVARCHAR(500)    NULL,
    city             NVARCHAR(100)    NULL,
    state            NVARCHAR(100)    NULL,
    pincode          NVARCHAR(10)     NULL,
    logo_url         NVARCHAR(1000)   NULL,
    bill_prefix      NVARCHAR(10)     NULL DEFAULT 'INV',
    bill_footer_note NVARCHAR(500)    NULL,
    -- What prints on a bill, JSON (migration 061). Shape: src/billSettings.js.
    bill_settings    NVARCHAR(2000)   NULL,
    -- Shop-wide app preferences (migration 083). Shape: src/businessPrefs.js.
    major_category_order NVARCHAR(MAX) NULL,
    paper_size       NVARCHAR(10)     NULL,
    kitchen_paper_size NVARCHAR(10)   NULL,
    kitchen_auto_print BIT            NULL,
    -- Online store (added via migration 037) — a public, shop-level ordering
    -- link. See online_orders at the bottom of this file.
    store_enabled          BIT           NOT NULL DEFAULT 0,
    -- Unguessable token in the public link. Defaulted (040) so EVERY business
    -- has one from the moment it is created, whether or not the insert names
    -- the column — turning the store on is then a single flag flip and the
    -- link is stable from day one.
    store_token            NVARCHAR(32)  NULL
        CONSTRAINT DF_businesses_store_token
        DEFAULT REPLACE(CONVERT(NVARCHAR(36), NEWID()), '-', ''),
    -- No pickup column: a customer can always collect, so pickup is the
    -- baseline every store offers. Delivery is the thing a shop opts into.
    store_delivery_enabled BIT           NOT NULL DEFAULT 0,
    store_delivery_charge  DECIMAL(10,2) NOT NULL DEFAULT 0,
    store_payment_qr_url   NVARCHAR(500) NULL,   -- the shop's own uploaded UPI QR
    -- VPA, e.g. shop@okhdfcbank (038). Lets checkout build a upi:// intent
    -- with the amount prefilled; the QR image alone cannot carry an amount.
    store_upi_id           NVARCHAR(100) NULL,
    store_advance_percent  DECIMAL(5,2)  NOT NULL DEFAULT 0,  -- 0 = none, 100 = full prepay
    store_payment_required BIT           NOT NULL DEFAULT 0,
    created_at       DATETIME2        NOT NULL DEFAULT GETUTCDATE()
);

-- Partial unique index: GSTIN must be unique across businesses if provided.
CREATE UNIQUE INDEX UQ_businesses_gst_number
    ON businesses (gst_number)
    WHERE gst_number IS NOT NULL;

-- The public store link resolves a business by this token, so it must be unique.
CREATE UNIQUE INDEX UQ_businesses_store_token
    ON businesses (store_token)
    WHERE store_token IS NOT NULL;

CREATE TABLE users (
    id               UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    business_id      UNIQUEIDENTIFIER NOT NULL,
    name             NVARCHAR(200)    NOT NULL,
    phone            NVARCHAR(20)     NOT NULL,
    pin_hash         NVARCHAR(255)    NOT NULL,
    role             NVARCHAR(20)     NOT NULL, -- 'owner' or 'cashier'
    failed_attempts  INT              NOT NULL DEFAULT 0,
    locked_until     DATETIME2        NULL,     -- NULL = not locked
    created_at       DATETIME2        NOT NULL DEFAULT GETUTCDATE(),

    CONSTRAINT FK_users_business
        FOREIGN KEY (business_id) REFERENCES businesses (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION,

    CONSTRAINT UQ_users_business_phone
        UNIQUE (business_id, phone)
);

CREATE INDEX IX_users_business_id ON users (business_id);

CREATE TABLE items (
    id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    business_id     UNIQUEIDENTIFIER NOT NULL,
    name            NVARCHAR(200)    NOT NULL,
    barcode         NVARCHAR(100)    NULL,
    -- Two free-text levels of grouping, both optional and neither normalized:
    -- major_category is the coarse group ("Chinese") and category the
    -- subcategory under it ("Chinese Starters"). There is no categories table —
    -- a category exists only while some active item carries that exact string,
    -- which is what the app's chip lists are derived from.
    major_category  NVARCHAR(100)    NULL,
    category        NVARCHAR(100)    NULL,
    -- NULL only for an item sold through its variants (each size carries its
    -- own price). Required for a plain item — enforced in routes/items.js.
    price           DECIMAL(10,2)    NULL,
    tax_rate        DECIMAL(5,2)     NULL,
    -- How to read `price` (and any variant price, which inherits this flag):
    -- 0 = tax-exclusive, GST is added on top; 1 = tax-inclusive/MRP, GST is
    -- already inside it and billing back-calculates the net rate.
    price_inclusive_tax BIT          NOT NULL DEFAULT 0,
    hsn_code        NVARCHAR(10)     NULL,   -- optional per-item HSN/SAC (GST)
    -- Optional shop-assigned number ("101"); searchable in billing. Unique among
    -- active items, enforced in routes/items.js. businesses.show_item_no decides
    -- whether billing shows it as "(101) Masala Dosa".
    item_no         NVARCHAR(30)     NULL,
    stock_quantity  DECIMAL(10,2)    NULL,
    unit            NVARCHAR(20)     NOT NULL DEFAULT 'piece',
    -- "1 box = 15 bottle" (migration 058). Entry/display only — stock and bill
    -- quantities stay in `unit`. NULL on a sized item; packs live on its sizes.
    pack_unit       NVARCHAR(20)     NULL,
    pack_size       DECIMAL(10,2)    NULL,
    is_active       BIT              NOT NULL DEFAULT 1,
    created_at      DATETIME2        NOT NULL DEFAULT GETUTCDATE(),

    CONSTRAINT FK_items_business
        FOREIGN KEY (business_id) REFERENCES businesses (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION
);

CREATE INDEX IX_items_business_id ON items (business_id);

-- Partial unique index: one barcode per business, NULLs excluded.
CREATE UNIQUE INDEX UQ_items_business_barcode
    ON items (business_id, barcode)
    WHERE barcode IS NOT NULL;

-- Product variants (e.g. sizes S/M/L/XL) with independent stock.
CREATE TABLE item_variants (
    id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    item_id             UNIQUEIDENTIFIER NOT NULL,
    label               NVARCHAR(50)     NOT NULL,
    price               DECIMAL(10,2)    NULL,
    barcode             NVARCHAR(100)    NULL,
    stock_quantity      DECIMAL(10,2)    NULL,
    low_stock_threshold DECIMAL(10,2)    NULL,
    pack_unit           NVARCHAR(20)     NULL,   -- this size's pack (migration 058)
    pack_size           DECIMAL(10,2)    NULL,
    unit                NVARCHAR(20)     NULL,   -- NULL = the item's unit (migration 075)
    sort_order          INT              NOT NULL DEFAULT 0,
    is_active           BIT              NOT NULL DEFAULT 1,
    created_at          DATETIME2        NOT NULL DEFAULT GETUTCDATE(),

    CONSTRAINT FK_item_variants_item
        FOREIGN KEY (item_id) REFERENCES items (id)
        ON UPDATE NO ACTION ON DELETE CASCADE
);

CREATE INDEX IX_item_variants_item_id ON item_variants (item_id);

CREATE UNIQUE INDEX UQ_item_variants_item_barcode
    ON item_variants (item_id, barcode)
    WHERE barcode IS NOT NULL;

-- Price lists (migration 059): an optional % rule plus fixed prices per item or
-- size. Billing sends list prices as line price_overrides; see 059 for why
-- item_id / variant_id carry no FK.
CREATE TABLE price_lists (
    id          UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    business_id UNIQUEIDENTIFIER NOT NULL,
    name        NVARCHAR(60)     NOT NULL,
    adjust_pct  DECIMAL(6,2)     NULL,
    is_active   BIT              NOT NULL DEFAULT 1,
    created_at  DATETIME2        NOT NULL DEFAULT GETUTCDATE(),

    CONSTRAINT FK_price_lists_business
        FOREIGN KEY (business_id) REFERENCES businesses (id)
);

CREATE INDEX IX_price_lists_business_id ON price_lists (business_id);

-- Quotations (migration 068): a quote given before the sale. Outside `bills`
-- so it takes no stock and no invoice number; `snapshot` is the billing
-- page's Bill-shaped cart JSON. Converted by POST /api/bills quotation_id.
CREATE TABLE quotations (
    id                 UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    business_id        UNIQUEIDENTIFIER NOT NULL,
    quotation_number   NVARCHAR(50)     NOT NULL,
    customer_name      NVARCHAR(200)    NULL,
    customer_phone     NVARCHAR(20)     NULL,
    total              DECIMAL(10,2)    NOT NULL,
    snapshot           NVARCHAR(MAX)    NOT NULL,
    status             NVARCHAR(20)     NOT NULL DEFAULT 'open', -- 'open', 'converted'
    bill_id            UNIQUEIDENTIFIER NULL,
    converted_at       DATETIME2        NULL,
    created_by_user_id UNIQUEIDENTIFIER NOT NULL,
    created_at         DATETIME2        NOT NULL DEFAULT GETUTCDATE(),
    updated_at         DATETIME2        NOT NULL DEFAULT GETUTCDATE(),

    CONSTRAINT FK_quotations_business
        FOREIGN KEY (business_id) REFERENCES businesses (id),
    CONSTRAINT UQ_quotations_business_number
        UNIQUE (business_id, quotation_number)
);

CREATE TABLE price_list_items (
    id            UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    price_list_id UNIQUEIDENTIFIER NOT NULL,
    item_id       UNIQUEIDENTIFIER NOT NULL,
    variant_id    UNIQUEIDENTIFIER NULL,
    price         DECIMAL(12,2)    NOT NULL,

    CONSTRAINT FK_price_list_items_list
        FOREIGN KEY (price_list_id) REFERENCES price_lists (id) ON DELETE CASCADE
);

CREATE UNIQUE INDEX UQ_price_list_items_line
    ON price_list_items (price_list_id, item_id, variant_id);

CREATE TABLE tables (
    id            UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    business_id   UNIQUEIDENTIFIER NOT NULL,
    table_number  NVARCHAR(20)     NOT NULL,
    floor_x       DECIMAL(10,2)    NOT NULL DEFAULT 0,
    floor_y       DECIMAL(10,2)    NOT NULL DEFAULT 0,
    status        NVARCHAR(20)     NOT NULL DEFAULT 'empty', -- 'empty', 'occupied', 'billed'
    created_at    DATETIME2        NOT NULL DEFAULT GETUTCDATE(),

    CONSTRAINT FK_tables_business
        FOREIGN KEY (business_id) REFERENCES businesses (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION,

    CONSTRAINT UQ_tables_business_table_number
        UNIQUE (business_id, table_number)
);

CREATE INDEX IX_tables_business_id ON tables (business_id);

CREATE TABLE bills (
    id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    business_id         UNIQUEIDENTIFIER NOT NULL,
    bill_number         NVARCHAR(50)     NOT NULL,
    table_id            UNIQUEIDENTIFIER NULL,
    customer_name       NVARCHAR(200)    NULL,
    customer_phone      NVARCHAR(20)     NULL,
    customer_address    NVARCHAR(500)    NULL,   -- migration 061
    customer_gstin      NVARCHAR(15)     NULL,   -- migration 061
    subtotal            DECIMAL(10,2)    NOT NULL,
    tax_amount          DECIMAL(10,2)    NOT NULL DEFAULT 0,
    -- Additional charges (delivery, packaging, ...) — migration 035. Folded
    -- into total (total = subtotal + tax_amount + charges_amount); no GST.
    charges_amount      DECIMAL(10,2)    NOT NULL DEFAULT 0,
    additional_charges  NVARCHAR(MAX)    NULL,     -- JSON [{"name","amount"}]
    total               DECIMAL(10,2)    NOT NULL,
    payment_mode        NVARCHAR(20)     NOT NULL, -- 'cash', 'upi', 'card', 'credit', 'other'
    status              NVARCHAR(20)     NOT NULL DEFAULT 'finalized', -- 'draft', 'finalized', 'voided'
    created_by_user_id  UNIQUEIDENTIFIER NOT NULL,
    -- Who settled it ("Billed by" on receipts/History). Migration 057; NULL on
    -- older bills, which fall back to created_by_user_id when read.
    finalized_by_user_id UNIQUEIDENTIFIER NULL,
    -- Pay after print (migration 085): when an unpaid draft was printed for the
    -- table. NULL = not printed, or edited since.
    printed_at          DATETIME2        NULL,
    order_no            INT              NULL,     -- held order's daily Order no. (migration 095)
    void_reason         NVARCHAR(200)    NULL,     -- why it was voided (migration 097)
    supply_type        NVARCHAR(3)      NULL,     -- 'B2B' / 'B2C', NULL = not flagged (migration 086)
    price_list_id       UNIQUEIDENTIFIER NULL,     -- list the bill was priced with (migration 059); no FK
    client_bill_id      NVARCHAR(36)     NULL,     -- idempotency key from Flutter offline queue (UUID v4)
    created_at          DATETIME2        NOT NULL DEFAULT GETUTCDATE(),

    CONSTRAINT FK_bills_business
        FOREIGN KEY (business_id) REFERENCES businesses (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION,

    -- SET NULL: preserves bill record when a table is hard-deleted.
    -- The app guards against deleting tables with active bills first.
    CONSTRAINT FK_bills_table
        FOREIGN KEY (table_id) REFERENCES tables (id)
        ON UPDATE NO ACTION ON DELETE SET NULL,

    -- NO ACTION: bills are financial records and must survive staff deletion.
    CONSTRAINT FK_bills_created_by_user
        FOREIGN KEY (created_by_user_id) REFERENCES users (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION,
    CONSTRAINT FK_bills_finalized_by_user
        FOREIGN KEY (finalized_by_user_id) REFERENCES users (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION,

    CONSTRAINT UQ_bills_business_bill_number
        UNIQUE (business_id, bill_number)
);

CREATE INDEX IX_bills_business_id        ON bills (business_id);
CREATE INDEX IX_bills_table_id           ON bills (table_id)          WHERE table_id IS NOT NULL;
CREATE INDEX IX_bills_created_by_user_id ON bills (created_by_user_id);

CREATE TABLE bill_items (
    id          UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    bill_id     UNIQUEIDENTIFIER NOT NULL,
    item_id     UNIQUEIDENTIFIER NULL,
    variant_id  UNIQUEIDENTIFIER NULL,
    item_name   NVARCHAR(200)    NOT NULL,
    quantity    DECIMAL(10,2)    NOT NULL,
    -- 4dp: holds a back-calculated net rate for tax-inclusive (MRP) items
    -- without rounding drift. Displayed to 2dp.
    unit_price  DECIMAL(12,4)    NOT NULL,
    tax_rate    DECIMAL(5,2)     NULL,
    hsn_code    NVARCHAR(10)     NULL,   -- snapshot of the item's HSN/SAC at sale time
    line_total  DECIMAL(10,2)    NOT NULL,
    -- ₹ off this line's net from the order card (migration 055). Display only:
    -- unit_price is already the discounted net rate.
    discount_amount DECIMAL(10,2) NOT NULL CONSTRAINT DF_bill_items_discount_amount DEFAULT 0,

    -- CASCADE: line items are owned by the bill.
    CONSTRAINT FK_bill_items_bill
        FOREIGN KEY (bill_id) REFERENCES bills (id)
        ON UPDATE NO ACTION ON DELETE CASCADE,

    -- SET NULL: items are soft-deleted (is_active=0); item_name snapshot is preserved.
    CONSTRAINT FK_bill_items_item
        FOREIGN KEY (item_id) REFERENCES items (id)
        ON UPDATE NO ACTION ON DELETE SET NULL,

    -- NO ACTION: variant stock target; item_name snapshot preserved on delete.
    CONSTRAINT FK_bill_items_variant
        FOREIGN KEY (variant_id) REFERENCES item_variants (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION
);

CREATE INDEX IX_bill_items_bill_id ON bill_items (bill_id);
CREATE INDEX IX_bill_items_item_id ON bill_items (item_id) WHERE item_id IS NOT NULL;
CREATE INDEX IX_bill_items_variant_id ON bill_items (variant_id) WHERE variant_id IS NOT NULL;

-- Kitchen Order Tickets (migration 096): one row per round sent to the
-- kitchen for a held order. "Already sent" = SUM(kot_items.quantity).
CREATE TABLE kots (
    id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_kots_id DEFAULT NEWID() PRIMARY KEY,
    business_id     UNIQUEIDENTIFIER NOT NULL,
    bill_id         UNIQUEIDENTIFIER NOT NULL,
    kot_no          INT              NOT NULL,           -- daily per business; 0 = backfilled
    business_date   DATE             NOT NULL,
    kind            NVARCHAR(10)     NOT NULL,           -- new | addon | cancel
    reason          NVARCHAR(200)    NULL,
    created_by      UNIQUEIDENTIFIER NULL,               -- NULL = QR diner / online customer
    created_at      DATETIME2        NOT NULL CONSTRAINT DF_kots_created DEFAULT GETUTCDATE(),
    claimed_at      DATETIME2        NULL,
    claimed_by      NVARCHAR(64)     NULL,
    printed_at      DATETIME2        NULL,
    failed_at       DATETIME2        NULL,
    acknowledged_at DATETIME2        NULL,
    reprinted_at    DATETIME2        NULL,
    CONSTRAINT FK_kots_bill FOREIGN KEY (bill_id) REFERENCES bills (id) ON DELETE CASCADE
);
CREATE INDEX IX_kots_bill ON kots (bill_id);
CREATE INDEX IX_kots_unprinted ON kots (business_id, created_at) WHERE printed_at IS NULL;
CREATE INDEX IX_kots_number ON kots (business_id, business_date, kot_no);

CREATE TABLE kot_items (
    id          UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_kot_items_id DEFAULT NEWID() PRIMARY KEY,
    kot_id      UNIQUEIDENTIFIER NOT NULL,
    item_id     UNIQUEIDENTIFIER NULL,
    variant_id  UNIQUEIDENTIFIER NULL,
    item_name   NVARCHAR(200)    NOT NULL,
    quantity    DECIMAL(10,2)    NOT NULL,                -- signed: − on a cancel
    CONSTRAINT FK_kot_items_kot FOREIGN KEY (kot_id) REFERENCES kots (id) ON DELETE CASCADE
);
CREATE INDEX IX_kot_items_kot ON kot_items (kot_id);

CREATE TABLE recurring_expenses (
    id           UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    business_id  UNIQUEIDENTIFIER NOT NULL,
    category     NVARCHAR(100)    NOT NULL,
    description  NVARCHAR(500)    NULL,
    amount       DECIMAL(10,2)    NOT NULL,
    payment_mode NVARCHAR(20)     NOT NULL DEFAULT 'cash',
    created_at   DATETIME2        NOT NULL DEFAULT GETUTCDATE(),

    CONSTRAINT FK_recurring_expenses_business
        FOREIGN KEY (business_id) REFERENCES businesses (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION
);

CREATE INDEX IX_recurring_expenses_biz_id ON recurring_expenses (business_id);

CREATE TABLE refresh_tokens (
    id           UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    user_id      UNIQUEIDENTIFIER NOT NULL,
    business_id  UNIQUEIDENTIFIER NOT NULL,
    token_hash   NVARCHAR(64)     NOT NULL,  -- SHA-256 hex of the raw refresh token
    family_id    UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID(), -- groups all rotated tokens from one login
    expires_at   DATETIME2        NOT NULL,
    revoked      BIT              NOT NULL DEFAULT 0,
    created_at   DATETIME2        NOT NULL DEFAULT GETUTCDATE(),

    -- CASCADE: tokens are owned by the user; hard-deleting a user cleans up tokens.
    CONSTRAINT FK_refresh_tokens_user
        FOREIGN KEY (user_id) REFERENCES users (id)
        ON UPDATE NO ACTION ON DELETE CASCADE,

    CONSTRAINT FK_refresh_tokens_business
        FOREIGN KEY (business_id) REFERENCES businesses (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION
);

CREATE INDEX IX_refresh_tokens_hash      ON refresh_tokens (token_hash);
CREATE INDEX IX_refresh_tokens_user_id   ON refresh_tokens (user_id);
CREATE INDEX IX_refresh_tokens_family_id ON refresh_tokens (family_id);

CREATE TABLE expenses (
    id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    business_id         UNIQUEIDENTIFIER NOT NULL,
    category            NVARCHAR(100)    NOT NULL, -- e.g. 'Rent', 'Salary', 'Utilities', 'Stock Purchase', 'Other'
    description         NVARCHAR(500)    NULL,
    amount              DECIMAL(10,2)    NOT NULL,
    payment_mode        NVARCHAR(20)     NOT NULL DEFAULT 'cash', -- 'cash', 'upi', 'card', 'other'
    expense_date        DATE             NOT NULL DEFAULT CAST(GETUTCDATE() AS DATE),
    created_by_user_id  UNIQUEIDENTIFIER NOT NULL,
    created_at          DATETIME2        NOT NULL DEFAULT GETUTCDATE(),

    CONSTRAINT FK_expenses_business
        FOREIGN KEY (business_id) REFERENCES businesses (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION,

    -- NO ACTION: expense records are financial audit trail.
    CONSTRAINT FK_expenses_created_by_user
        FOREIGN KEY (created_by_user_id) REFERENCES users (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION
);

CREATE INDEX IX_expenses_business_id        ON expenses (business_id);
CREATE INDEX IX_expenses_created_by_user_id ON expenses (created_by_user_id);

-- =============================================================================
-- audit_logs: immutable append-only trail of every significant action.
-- Rows are never updated or deleted.
-- =============================================================================
CREATE TABLE audit_logs (
    id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    business_id     UNIQUEIDENTIFIER NOT NULL,
    user_id         UNIQUEIDENTIFIER NULL,      -- NULL for system events
    user_name       NVARCHAR(200)    NULL,      -- snapshot; survives user deletion
    event_type      NVARCHAR(50)     NOT NULL,
    entity_id       UNIQUEIDENTIFIER NULL,
    entity_label    NVARCHAR(200)    NULL,
    old_value       NVARCHAR(MAX)    NULL,      -- JSON
    new_value       NVARCHAR(MAX)    NULL,      -- JSON
    description     NVARCHAR(1000)   NULL,
    created_at      DATETIME2        NOT NULL DEFAULT GETUTCDATE(),

    CONSTRAINT CK_audit_logs_event_type CHECK (event_type IN (
        'bill_created', 'bill_finalized', 'bill_voided',
        'bill_items_added', 'bill_items_updated',
        'item_created', 'item_price_changed', 'item_stock_adjusted', 'item_deleted',
        'staff_added', 'staff_updated', 'staff_deleted',
        'user_login', 'user_login_failed', 'user_locked',
        'business_profile_updated',
        -- Added by migration 010
        'account_deletion_requested', 'account_deletion_cancelled', 'account_deleted',
        -- Added by migration 034
        'vendor_bill_created', 'vendor_bill_updated', 'vendor_bill_deleted'
    ))
);

CREATE INDEX IX_audit_logs_business_created
    ON audit_logs (business_id, created_at DESC);

CREATE INDEX IX_audit_logs_entity
    ON audit_logs (entity_id, created_at DESC)
    WHERE entity_id IS NOT NULL;

CREATE INDEX IX_audit_logs_user
    ON audit_logs (user_id, created_at DESC)
    WHERE user_id IS NOT NULL;

CREATE INDEX IX_audit_logs_event_type
    ON audit_logs (business_id, event_type, created_at DESC);

-- =============================================================================
-- whatsapp_otp_log: stores hashed OTPs for phone verification flows.
-- Rows are never hard-deleted — used=1 means consumed or superseded.
-- =============================================================================
CREATE TABLE whatsapp_otp_log (
    id           UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    phone        NVARCHAR(20)     NOT NULL,  -- normalised: "91XXXXXXXXXX"
    purpose      NVARCHAR(20)     NOT NULL,  -- 'register' | 'forgot_pin'
    otp_hash     NVARCHAR(64)     NOT NULL,  -- SHA-256 hex of the 6-digit OTP
    used         BIT              NOT NULL DEFAULT 0,
    expires_at   DATETIME2        NOT NULL,
    status       NVARCHAR(20)     NULL,      -- 'sent' | 'failed' | 'skipped'
    campaign_id  NVARCHAR(100)    NULL,      -- SMSala ReturnData
    error_detail NVARCHAR(500)    NULL,
    created_at   DATETIME2        NOT NULL DEFAULT GETUTCDATE(),

    CONSTRAINT CK_whatsapp_otp_log_purpose CHECK (purpose IN ('register', 'forgot_pin'))
);

CREATE INDEX IX_whatsapp_otp_log_phone_purpose
    ON whatsapp_otp_log (phone, purpose, used, expires_at);

-- ---------------------------------------------------------------------------
-- Vendor bills (purchase invoices) — added by migration 034
-- ---------------------------------------------------------------------------
-- The inward-supply counterpart to `bills`. Unlike `expenses` (a flat amount),
-- a vendor bill has line items that INCREASE stock and carries the GST detail
-- needed for input tax credit: supplier GSTIN, their invoice number/date, and
-- the taxable/tax split.
CREATE TABLE vendor_bills (
    id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    business_id         UNIQUEIDENTIFIER NOT NULL,
    vendor_name         NVARCHAR(200)    NOT NULL,
    vendor_gstin        NVARCHAR(15)     NULL,   -- NULL = unregistered: no ITC
    vendor_state        NVARCHAR(100)    NULL,
    invoice_number      NVARCHAR(50)     NOT NULL,
    invoice_date        DATE             NOT NULL,
    subtotal            DECIMAL(12,2)    NOT NULL DEFAULT 0,
    tax_amount          DECIMAL(12,2)    NOT NULL DEFAULT 0,
    cgst_amount         DECIMAL(12,2)    NOT NULL DEFAULT 0,
    sgst_amount         DECIMAL(12,2)    NOT NULL DEFAULT 0,
    igst_amount         DECIMAL(12,2)    NOT NULL DEFAULT 0,
    cess_amount         DECIMAL(12,2)    NOT NULL DEFAULT 0,
    discount_amount     DECIMAL(12,2)    NOT NULL DEFAULT 0,
    round_off           DECIMAL(10,2)    NOT NULL DEFAULT 0,
    total               DECIMAL(12,2)    NOT NULL DEFAULT 0,
    is_interstate       BIT              NOT NULL DEFAULT 0,  -- IGST vs CGST/SGST
    itc_eligible        BIT              NOT NULL DEFAULT 1,  -- 0 = blocked, s.17(5)
    reverse_charge      BIT              NOT NULL DEFAULT 0,
    payment_mode        NVARCHAR(20)     NOT NULL DEFAULT 'cash',
    payment_status      NVARCHAR(20)     NOT NULL DEFAULT 'paid',
    amount_paid         DECIMAL(12,2)    NOT NULL DEFAULT 0,
    notes               NVARCHAR(500)    NULL,
    stock_applied       BIT              NOT NULL DEFAULT 0,  -- did this move stock?
    created_by_user_id  UNIQUEIDENTIFIER NOT NULL,
    created_at          DATETIME2        NOT NULL DEFAULT GETUTCDATE(),
    updated_at          DATETIME2        NOT NULL DEFAULT GETUTCDATE(),

    CONSTRAINT FK_vendor_bills_business
        FOREIGN KEY (business_id) REFERENCES businesses (id)
        ON UPDATE NO ACTION ON DELETE CASCADE,

    -- NO ACTION: purchase records are financial audit trail (mirrors expenses).
    CONSTRAINT FK_vendor_bills_created_by_user
        FOREIGN KEY (created_by_user_id) REFERENCES users (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION,

    CONSTRAINT CK_vendor_bills_payment_status
        CHECK (payment_status IN ('paid', 'unpaid', 'partial'))
);

CREATE INDEX IX_vendor_bills_business_date
    ON vendor_bills (business_id, invoice_date DESC);

CREATE INDEX IX_vendor_bills_recon
    ON vendor_bills (business_id, vendor_gstin, invoice_number)
    WHERE vendor_gstin IS NOT NULL;

CREATE UNIQUE INDEX UQ_vendor_bills_invoice
    ON vendor_bills (business_id, vendor_gstin, invoice_number)
    WHERE vendor_gstin IS NOT NULL;

CREATE TABLE vendor_bill_items (
    id               UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    vendor_bill_id   UNIQUEIDENTIFIER NOT NULL,
    -- At most one target; all NULL = a service/freight line (ITC, no stock).
    item_id          UNIQUEIDENTIFIER NULL,
    variant_id       UNIQUEIDENTIFIER NULL,
    raw_material_id  UNIQUEIDENTIFIER NULL,
    item_name        NVARCHAR(200)    NOT NULL,  -- snapshot
    quantity         DECIMAL(10,2)    NOT NULL,
    unit             NVARCHAR(20)     NULL,
    unit_price       DECIMAL(12,4)    NOT NULL,  -- net rate, 4dp like bill_items
    tax_rate         DECIMAL(5,2)     NULL,
    hsn_code         NVARCHAR(10)     NULL,
    line_total       DECIMAL(12,2)    NOT NULL,
    sort_order       INT              NOT NULL DEFAULT 0,

    CONSTRAINT FK_vendor_bill_items_bill
        FOREIGN KEY (vendor_bill_id) REFERENCES vendor_bills (id)
        ON UPDATE NO ACTION ON DELETE CASCADE,

    CONSTRAINT FK_vendor_bill_items_item
        FOREIGN KEY (item_id) REFERENCES items (id)
        ON UPDATE NO ACTION ON DELETE SET NULL,

    -- NO ACTION avoids multiple cascade paths (variant -> item -> business).
    CONSTRAINT FK_vendor_bill_items_variant
        FOREIGN KEY (variant_id) REFERENCES item_variants (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION,

    CONSTRAINT FK_vendor_bill_items_raw_material
        FOREIGN KEY (raw_material_id) REFERENCES raw_materials (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION,

    CONSTRAINT CK_vendor_bill_items_single_target CHECK (
        (CASE WHEN item_id         IS NOT NULL THEN 1 ELSE 0 END) +
        (CASE WHEN variant_id      IS NOT NULL THEN 1 ELSE 0 END) +
        (CASE WHEN raw_material_id IS NOT NULL THEN 1 ELSE 0 END) <= 1
    )
);

CREATE INDEX IX_vendor_bill_items_bill ON vendor_bill_items (vendor_bill_id);
CREATE INDEX IX_vendor_bill_items_item ON vendor_bill_items (item_id) WHERE item_id IS NOT NULL;
CREATE INDEX IX_vendor_bill_items_variant ON vendor_bill_items (variant_id) WHERE variant_id IS NOT NULL;
CREATE INDEX IX_vendor_bill_items_raw_material ON vendor_bill_items (raw_material_id) WHERE raw_material_id IS NOT NULL;

-- =============================================================================
-- Online store (migration 037)
-- =============================================================================
-- Orders placed from the public shop link. They are NOT bills: an order sits in
-- a pending queue until the owner accepts it, and only then is a draft bill
-- created (online_orders.bill_id). Rejected orders never touch the books, which
-- is why order_number is its own series and not a bill number.
CREATE TABLE online_orders (
    id                 UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    business_id        UNIQUEIDENTIFIER NOT NULL,
    order_number       NVARCHAR(50)     NOT NULL,   -- 'ORD-0001', per business

    customer_name      NVARCHAR(200)    NULL,
    customer_phone     NVARCHAR(20)     NOT NULL,   -- OTP-verified

    fulfilment         NVARCHAR(20)     NOT NULL,   -- 'pickup' | 'delivery'
    address            NVARCHAR(500)    NULL,       -- required when 'delivery'
    note               NVARCHAR(500)    NULL,

    -- total = subtotal + delivery_charge. No GST here: tax is applied by the
    -- normal billing path once the order is accepted.
    subtotal           DECIMAL(10,2)    NOT NULL DEFAULT 0,
    delivery_charge    DECIMAL(10,2)    NOT NULL DEFAULT 0,
    total              DECIMAL(10,2)    NOT NULL DEFAULT 0,

    -- amount_due is what the store ASKED for up front (store_advance_percent of
    -- total). paid_amount + payment_txn_id are what the customer CLAIMS — a
    -- typed UPI reference cannot be verified server-side, hence 'claimed' being
    -- a distinct state from 'verified' (the owner confirms it when accepting).
    amount_due         DECIMAL(10,2)    NOT NULL DEFAULT 0,
    paid_amount        DECIMAL(10,2)    NOT NULL DEFAULT 0,
    payment_txn_id     NVARCHAR(64)     NULL,
    payment_status     NVARCHAR(20)     NOT NULL DEFAULT 'unpaid', -- 'unpaid','claimed','verified'

    status             NVARCHAR(20)     NOT NULL DEFAULT 'pending', -- 'pending','accepted','rejected'
    reject_reason      NVARCHAR(200)    NULL,
    bill_id            UNIQUEIDENTIFIER NULL,     -- the draft bill, once accepted
    decided_by_user_id UNIQUEIDENTIFIER NULL,
    decided_at         DATETIME2        NULL,
    created_at         DATETIME2        NOT NULL DEFAULT GETUTCDATE(),

    CONSTRAINT FK_online_orders_business
        FOREIGN KEY (business_id) REFERENCES businesses (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION,

    -- SET NULL: voiding the bill must not erase the order history.
    CONSTRAINT FK_online_orders_bill
        FOREIGN KEY (bill_id) REFERENCES bills (id)
        ON UPDATE NO ACTION ON DELETE SET NULL,

    CONSTRAINT FK_online_orders_decided_by_user
        FOREIGN KEY (decided_by_user_id) REFERENCES users (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION,

    CONSTRAINT UQ_online_orders_business_order_number
        UNIQUE (business_id, order_number),

    CONSTRAINT CK_online_orders_fulfilment
        CHECK (fulfilment IN ('pickup', 'delivery')),

    CONSTRAINT CK_online_orders_payment_status
        CHECK (payment_status IN ('unpaid', 'claimed', 'verified')),

    CONSTRAINT CK_online_orders_status
        CHECK (status IN ('pending', 'accepted', 'rejected'))
);

CREATE INDEX IX_online_orders_business_status ON online_orders (business_id, status, created_at DESC);
CREATE INDEX IX_online_orders_business_phone  ON online_orders (business_id, customer_phone, created_at DESC);

-- Same column shape as bill_items, so accepting an order copies the lines
-- straight across: unit_price is already the NET rate at 4dp.
CREATE TABLE online_order_items (
    id          UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    order_id    UNIQUEIDENTIFIER NOT NULL,
    item_id     UNIQUEIDENTIFIER NULL,
    variant_id  UNIQUEIDENTIFIER NULL,
    item_name   NVARCHAR(200)    NOT NULL,   -- snapshot; survives item deletion
    quantity    DECIMAL(10,2)    NOT NULL,
    unit_price  DECIMAL(12,4)    NOT NULL,
    tax_rate    DECIMAL(5,2)     NULL,
    line_total  DECIMAL(10,2)    NOT NULL,

    CONSTRAINT FK_online_order_items_order
        FOREIGN KEY (order_id) REFERENCES online_orders (id)
        ON UPDATE NO ACTION ON DELETE CASCADE,

    CONSTRAINT FK_online_order_items_item
        FOREIGN KEY (item_id) REFERENCES items (id)
        ON UPDATE NO ACTION ON DELETE SET NULL,

    -- NO ACTION: a cascade here would add a second path (variant -> item).
    CONSTRAINT FK_online_order_items_variant
        FOREIGN KEY (variant_id) REFERENCES item_variants (id)
        ON UPDATE NO ACTION ON DELETE NO ACTION
);

CREATE INDEX IX_online_order_items_order ON online_order_items (order_id);
