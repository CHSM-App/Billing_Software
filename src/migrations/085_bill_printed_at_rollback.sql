-- Drops what migration 085 added. Roll the code back too.
IF COL_LENGTH('bills', 'printed_at') IS NOT NULL
    ALTER TABLE bills DROP COLUMN printed_at
GO
