IF COL_LENGTH('engagement_settings', 'regular_on') IS NOT NULL
BEGIN
    ALTER TABLE engagement_settings DROP CONSTRAINT DF_engagement_regular_on
    ALTER TABLE engagement_settings DROP COLUMN regular_on
END
GO
IF COL_LENGTH('engagement_settings', 'regular_bonus') IS NOT NULL
BEGIN
    ALTER TABLE engagement_settings DROP CONSTRAINT DF_engagement_regular_bonus
    ALTER TABLE engagement_settings DROP COLUMN regular_bonus
END
GO
IF COL_LENGTH('engagement_settings', 'regular_min_visits') IS NOT NULL
BEGIN
    ALTER TABLE engagement_settings DROP CONSTRAINT DF_engagement_regular_min
    ALTER TABLE engagement_settings DROP COLUMN regular_min_visits
END
GO
