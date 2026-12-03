-- =============================================================================
-- Migration 083: shop-wide app preferences
--
-- Until now these lived only in each device's local storage, so a reinstall or
-- a second device started from scratch:
--
--   * major_category_order — the billing screen's major-category chip order,
--     JSON list of names. Owner-arranged, one order for the whole shop.
--   * paper_size           — billing print size (mm58/mm80/mm112/a5/a4).
--   * kitchen_paper_size   — kitchen ticket roll (mm58/mm80/mm112).
--   * kitchen_auto_print   — print a kitchen ticket when an order arrives.
--
-- The selected printer itself (Bluetooth/USB/IP) stays on the device.
-- All NULL-able, no defaults: NULL = never saved here, so each device keeps
-- whatever it has locally (src/businessPrefs.js).
-- =============================================================================

IF COL_LENGTH('businesses', 'major_category_order') IS NULL
    ALTER TABLE businesses ADD major_category_order NVARCHAR(MAX) NULL
GO

IF COL_LENGTH('businesses', 'paper_size') IS NULL
    ALTER TABLE businesses ADD paper_size NVARCHAR(10) NULL
GO

IF COL_LENGTH('businesses', 'kitchen_paper_size') IS NULL
    ALTER TABLE businesses ADD kitchen_paper_size NVARCHAR(10) NULL
GO

IF COL_LENGTH('businesses', 'kitchen_auto_print') IS NULL
    ALTER TABLE businesses ADD kitchen_auto_print BIT NULL
GO
