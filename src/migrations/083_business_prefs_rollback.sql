-- Drops what migration 083 added. Devices keep their local copies. Roll the
-- code back too.
IF COL_LENGTH('businesses', 'kitchen_auto_print') IS NOT NULL
    ALTER TABLE businesses DROP COLUMN kitchen_auto_print
GO

IF COL_LENGTH('businesses', 'kitchen_paper_size') IS NOT NULL
    ALTER TABLE businesses DROP COLUMN kitchen_paper_size
GO

IF COL_LENGTH('businesses', 'paper_size') IS NOT NULL
    ALTER TABLE businesses DROP COLUMN paper_size
GO

IF COL_LENGTH('businesses', 'major_category_order') IS NOT NULL
    ALTER TABLE businesses DROP COLUMN major_category_order
GO
