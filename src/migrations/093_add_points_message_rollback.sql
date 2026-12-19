IF COL_LENGTH('engagement_settings', 'points_msg_on') IS NOT NULL
BEGIN
    ALTER TABLE engagement_settings DROP CONSTRAINT DF_engagement_points_msg
    ALTER TABLE engagement_settings DROP COLUMN points_msg_on
END
GO
