-- Migration 091: "regular customer" thank-you automation (OFF until the owner enables it).
-- regular_bonus 0 = message only, no points. A regular = regular_min_visits bills in 90 days.
IF COL_LENGTH('engagement_settings', 'regular_on') IS NULL
    ALTER TABLE engagement_settings ADD regular_on BIT NOT NULL CONSTRAINT DF_engagement_regular_on DEFAULT 0
GO
IF COL_LENGTH('engagement_settings', 'regular_bonus') IS NULL
    ALTER TABLE engagement_settings ADD regular_bonus INT NOT NULL CONSTRAINT DF_engagement_regular_bonus DEFAULT 0
GO
IF COL_LENGTH('engagement_settings', 'regular_min_visits') IS NULL
    ALTER TABLE engagement_settings ADD regular_min_visits INT NOT NULL CONSTRAINT DF_engagement_regular_min DEFAULT 3
GO
