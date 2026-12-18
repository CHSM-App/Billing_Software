-- Migration 090: bonus loyalty points sent with birthday / anniversary messages.
-- 0 = no bonus (default). Credited once per customer per year, together with the message.
IF COL_LENGTH('engagement_settings', 'birthday_bonus') IS NULL
    ALTER TABLE engagement_settings ADD birthday_bonus INT NOT NULL CONSTRAINT DF_engagement_birthday_bonus DEFAULT 0
GO
IF COL_LENGTH('engagement_settings', 'anniversary_bonus') IS NULL
    ALTER TABLE engagement_settings ADD anniversary_bonus INT NOT NULL CONSTRAINT DF_engagement_anniversary_bonus DEFAULT 0
GO
