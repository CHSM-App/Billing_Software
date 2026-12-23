-- =============================================================================
-- Migration 085: bills.printed_at — pay after print
--
-- With Billing Setup's "pay after print" on, a draft can be printed WITHOUT a
-- payment mode and handed to the table; the customer pays later and the bill
-- is finalized with the mode actually used.
--
--   * printed_at — when that unpaid bill was last printed. NULL = not printed,
--     or edited since (adding items clears it, so staff print again).
--
-- While set, the bill's table shows as 'billed' and QR self-ordering on it is
-- refused. Finalize/void free the table as before. NULL-able, no default:
-- every existing bill is "not printed".
-- =============================================================================

IF COL_LENGTH('bills', 'printed_at') IS NULL
    ALTER TABLE bills ADD printed_at DATETIME2 NULL
GO
