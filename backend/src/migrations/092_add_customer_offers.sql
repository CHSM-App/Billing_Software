-- Migration 092: discount offers for birthday / anniversary / regular customers.
--   * customer_offers — one voucher per customer per occasion (the unique index
--     on (customer_id, kind, dedupe_key) is the once-a-year guard). It is "used"
--     when a bill carries its id; a voided bill frees it again (checked at read
--     time, nothing to undo).
--   * engagement_settings — the owner's offer: percent or flat, per occasion,
--     how many days it stays valid, and an optional cap in rupees. 0 = no offer.
IF OBJECT_ID('customer_offers', 'U') IS NULL
CREATE TABLE customer_offers (
    id           UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
    business_id  UNIQUEIDENTIFIER NOT NULL,
    customer_id  UNIQUEIDENTIFIER NOT NULL,
    kind         NVARCHAR(30)     NOT NULL,
    dedupe_key   NVARCHAR(100)    NOT NULL,
    type         NVARCHAR(10)     NOT NULL,       -- 'percent' | 'flat'
    value        DECIMAL(10,2)    NOT NULL,
    max_amount   DECIMAL(10,2)    NULL,           -- cap in rupees, NULL = none
    expires_at   DATE             NOT NULL,       -- last valid day (inclusive)
    used_bill_id UNIQUEIDENTIFIER NULL,
    created_at   DATETIME2        NOT NULL DEFAULT GETUTCDATE()
)
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_customer_offers_once')
    CREATE UNIQUE INDEX UX_customer_offers_once ON customer_offers (customer_id, kind, dedupe_key)
GO
IF COL_LENGTH('engagement_settings', 'offer_type') IS NULL
    ALTER TABLE engagement_settings ADD offer_type NVARCHAR(10) NOT NULL CONSTRAINT DF_eng_offer_type DEFAULT 'percent'
GO
IF COL_LENGTH('engagement_settings', 'offer_valid_days') IS NULL
    ALTER TABLE engagement_settings ADD offer_valid_days INT NOT NULL CONSTRAINT DF_eng_offer_days DEFAULT 7
GO
IF COL_LENGTH('engagement_settings', 'offer_max') IS NULL
    ALTER TABLE engagement_settings ADD offer_max INT NOT NULL CONSTRAINT DF_eng_offer_max DEFAULT 0
GO
IF COL_LENGTH('engagement_settings', 'birthday_offer') IS NULL
    ALTER TABLE engagement_settings ADD birthday_offer INT NOT NULL CONSTRAINT DF_eng_birthday_offer DEFAULT 0
GO
IF COL_LENGTH('engagement_settings', 'anniversary_offer') IS NULL
    ALTER TABLE engagement_settings ADD anniversary_offer INT NOT NULL CONSTRAINT DF_eng_anniv_offer DEFAULT 0
GO
IF COL_LENGTH('engagement_settings', 'regular_offer') IS NULL
    ALTER TABLE engagement_settings ADD regular_offer INT NOT NULL CONSTRAINT DF_eng_regular_offer DEFAULT 0
GO
