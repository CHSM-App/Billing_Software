-- Migration 093: WhatsApp "you earned N points, balance M" after a paid bill.
-- OFF until the owner turns it on (it also needs loyalty enabled).
IF COL_LENGTH('engagement_settings', 'points_msg_on') IS NULL
    ALTER TABLE engagement_settings ADD points_msg_on BIT NOT NULL CONSTRAINT DF_engagement_points_msg DEFAULT 0
GO
