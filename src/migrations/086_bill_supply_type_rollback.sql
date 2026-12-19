-- Drops what migration 086 added. Roll the code back too.
IF COL_LENGTH('bills', 'supply_type') IS NOT NULL
    ALTER TABLE bills DROP COLUMN supply_type
GO
