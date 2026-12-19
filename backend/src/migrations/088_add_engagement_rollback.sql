-- Drops what migration 088 added. Roll the code back too.
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_campaign_messages_dedupe')
    DROP INDEX UX_campaign_messages_dedupe ON campaign_messages
GO
IF COL_LENGTH('campaign_messages', 'dedupe_key') IS NOT NULL ALTER TABLE campaign_messages DROP COLUMN dedupe_key
GO
IF COL_LENGTH('campaign_messages', 'kind') IS NOT NULL ALTER TABLE campaign_messages DROP COLUMN kind
GO
IF OBJECT_ID('engagement_templates', 'U') IS NOT NULL DROP TABLE engagement_templates
GO
IF OBJECT_ID('engagement_settings', 'U') IS NOT NULL DROP TABLE engagement_settings
GO
