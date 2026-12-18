IF OBJECT_ID('customer_offers', 'U') IS NOT NULL DROP TABLE customer_offers
GO
IF COL_LENGTH('engagement_settings', 'offer_type') IS NOT NULL
BEGIN
    ALTER TABLE engagement_settings DROP CONSTRAINT DF_eng_offer_type, DF_eng_offer_days, DF_eng_offer_max,
        DF_eng_birthday_offer, DF_eng_anniv_offer, DF_eng_regular_offer
    ALTER TABLE engagement_settings DROP COLUMN offer_type, offer_valid_days, offer_max,
        birthday_offer, anniversary_offer, regular_offer
END
GO
