-- =============================================================================
-- Migration 088: automated customer engagement (birthday, anniversary,
-- miss-you, yearly invite)
--
--   * engagement_settings — one row per business. Every automation is OFF until
--     the owner switches it on (each message costs money on the shared
--     WhatsApp account).
--   * engagement_templates — the owner's own wording per automation. No row =
--     the default wording in src/engagement.js.
--   * campaign_messages gains kind + dedupe_key. The filtered unique index on
--     (customer_id, kind, dedupe_key) is what makes the daily job safe to run
--     twice: "birthday:2027" for a customer can be queued at most once.
--     Manual campaigns keep kind NULL and are unaffected.
-- =============================================================================

IF OBJECT_ID('engagement_settings', 'U') IS NULL
CREATE TABLE engagement_settings (
    business_id            UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
    birthday_on            BIT NOT NULL DEFAULT 0,
    anniversary_on         BIT NOT NULL DEFAULT 0,
    miss_you_on            BIT NOT NULL DEFAULT 0,
    yearly_on              BIT NOT NULL DEFAULT 0,
    birthday_days_before   INT NOT NULL DEFAULT 7,    -- also used for anniversaries
    miss_you_fallback_days INT NOT NULL DEFAULT 45,   -- for customers with too few visits to know their rhythm
    yearly_days_before     INT NOT NULL DEFAULT 14,
    max_per_30d            INT NOT NULL DEFAULT 4,    -- automated messages per customer per 30 days
    updated_at             DATETIME2 NOT NULL DEFAULT GETUTCDATE()
)
GO

IF OBJECT_ID('engagement_templates', 'U') IS NULL
CREATE TABLE engagement_templates (
    business_id UNIQUEIDENTIFIER NOT NULL,
    kind        NVARCHAR(30)     NOT NULL,
    body        NVARCHAR(500)    NOT NULL,
    PRIMARY KEY (business_id, kind)
)
GO

IF COL_LENGTH('campaign_messages', 'kind') IS NULL
    ALTER TABLE campaign_messages ADD kind NVARCHAR(30) NULL
GO
IF COL_LENGTH('campaign_messages', 'dedupe_key') IS NULL
    ALTER TABLE campaign_messages ADD dedupe_key NVARCHAR(100) NULL
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_campaign_messages_dedupe')
CREATE UNIQUE INDEX UX_campaign_messages_dedupe
    ON campaign_messages (customer_id, kind, dedupe_key)
    WHERE dedupe_key IS NOT NULL
GO
