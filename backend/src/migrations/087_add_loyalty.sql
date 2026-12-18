-- =============================================================================
-- Migration 087: loyalty points + customer profile fields
--
--   * customers.birthday / anniversary / notes — what a bill cannot hold.
--   * loyalty_settings — one row per business; OFF until the owner enables it.
--     Default rule: 200 points per Rs 1,000, 1 point = Rs 1.
--   * loyalty_ledger — append-only. A balance is SUM(points), never stored, so
--     it cannot drift (same rule as visit count / spend on customers).
--     kind: earn | redeem | void_earn | void_redeem | adjust
--     The unique index on (bill_id, kind) makes earning / redeeming / voiding
--     idempotent: a retried or offline-replayed bill can never count twice.
--
-- bills is NOT touched. A redemption is recorded as part of bills.discount_amount.
-- =============================================================================

IF COL_LENGTH('customers', 'birthday') IS NULL    ALTER TABLE customers ADD birthday DATE NULL
GO
IF COL_LENGTH('customers', 'anniversary') IS NULL ALTER TABLE customers ADD anniversary DATE NULL
GO
IF COL_LENGTH('customers', 'notes') IS NULL       ALTER TABLE customers ADD notes NVARCHAR(500) NULL
GO

IF OBJECT_ID('loyalty_settings', 'U') IS NULL
CREATE TABLE loyalty_settings (
    business_id       UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
    enabled           BIT              NOT NULL DEFAULT 0,
    enabled_at        DATETIME2        NULL,    -- only bills after this earn points
    earn_points       INT              NOT NULL DEFAULT 200,
    earn_per_amount   DECIMAL(10,2)    NOT NULL DEFAULT 1000,
    point_value       DECIMAL(10,2)    NOT NULL DEFAULT 1,
    min_redeem_points INT              NOT NULL DEFAULT 0,
    max_redeem_pct    DECIMAL(5,2)     NOT NULL DEFAULT 100,
    updated_at        DATETIME2        NOT NULL DEFAULT GETUTCDATE()
)
GO

IF OBJECT_ID('loyalty_ledger', 'U') IS NULL
CREATE TABLE loyalty_ledger (
    id          UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    business_id UNIQUEIDENTIFIER NOT NULL,
    customer_id UNIQUEIDENTIFIER NOT NULL,
    bill_id     UNIQUEIDENTIFIER NULL,
    kind        NVARCHAR(20)     NOT NULL,
    points      INT              NOT NULL,
    note        NVARCHAR(200)    NULL,
    created_by  UNIQUEIDENTIFIER NULL,
    created_at  DATETIME2        NOT NULL DEFAULT GETUTCDATE()
)
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_loyalty_ledger_customer')
CREATE INDEX IX_loyalty_ledger_customer ON loyalty_ledger (customer_id, created_at)
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_loyalty_ledger_bill_kind')
CREATE UNIQUE INDEX UX_loyalty_ledger_bill_kind ON loyalty_ledger (bill_id, kind) WHERE bill_id IS NOT NULL
GO
