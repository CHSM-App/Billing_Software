-- Migration 089: "new dish" automation switch (OFF until the owner enables it).
IF COL_LENGTH('engagement_settings', 'new_dish_on') IS NULL
    ALTER TABLE engagement_settings ADD new_dish_on BIT NOT NULL CONSTRAINT DF_engagement_new_dish DEFAULT 0
GO
