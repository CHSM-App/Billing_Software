-- =============================================================================
-- Migration 086: bills.supply_type — B2B / B2C flag
--
-- Set on the billing screen: 'B2B' (sale to a registered buyer) or 'B2C'.
-- NULL = not flagged: every existing bill and every bill from an older app.
-- GST reports can fall back to "customer_gstin present = B2B" for those.
-- =============================================================================

IF COL_LENGTH('bills', 'supply_type') IS NULL
    ALTER TABLE bills ADD supply_type NVARCHAR(3) NULL
GO
