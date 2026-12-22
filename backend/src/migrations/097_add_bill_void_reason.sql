-- Migration 097: why a bill was voided — picked from presets or typed when
-- voiding from History, shown on the voided bill.
IF COL_LENGTH('bills', 'void_reason') IS NULL
    ALTER TABLE bills ADD void_reason NVARCHAR(200) NULL
GO
