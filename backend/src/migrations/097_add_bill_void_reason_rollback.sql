IF COL_LENGTH('bills', 'void_reason') IS NOT NULL
    ALTER TABLE bills DROP COLUMN void_reason
GO
