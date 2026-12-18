IF COL_LENGTH('engagement_settings', 'birthday_bonus') IS NOT NULL
BEGIN
    ALTER TABLE engagement_settings DROP CONSTRAINT DF_engagement_birthday_bonus
    ALTER TABLE engagement_settings DROP COLUMN birthday_bonus
END
GO
IF COL_LENGTH('engagement_settings', 'anniversary_bonus') IS NOT NULL
BEGIN
    ALTER TABLE engagement_settings DROP CONSTRAINT DF_engagement_anniversary_bonus
    ALTER TABLE engagement_settings DROP COLUMN anniversary_bonus
END
GO
