IF COL_LENGTH('engagement_settings', 'new_dish_on') IS NOT NULL
BEGIN
    ALTER TABLE engagement_settings DROP CONSTRAINT DF_engagement_new_dish
    ALTER TABLE engagement_settings DROP COLUMN new_dish_on
END
GO
