IF COL_LENGTH('bills', 'order_no') IS NOT NULL
    ALTER TABLE bills DROP COLUMN order_no
GO
