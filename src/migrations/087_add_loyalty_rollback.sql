-- Drops what migration 087 added. Roll the code back too. Loses all points.
IF OBJECT_ID('loyalty_ledger', 'U') IS NOT NULL DROP TABLE loyalty_ledger
GO
IF OBJECT_ID('loyalty_settings', 'U') IS NOT NULL DROP TABLE loyalty_settings
GO
IF COL_LENGTH('customers', 'notes') IS NOT NULL       ALTER TABLE customers DROP COLUMN notes
GO
IF COL_LENGTH('customers', 'anniversary') IS NOT NULL ALTER TABLE customers DROP COLUMN anniversary
GO
IF COL_LENGTH('customers', 'birthday') IS NOT NULL    ALTER TABLE customers DROP COLUMN birthday
GO
