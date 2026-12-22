-- Drops what migration 096 added. Roll the code back too.
IF OBJECT_ID('kot_items', 'U') IS NOT NULL
    DROP TABLE kot_items
GO
IF OBJECT_ID('kots', 'U') IS NOT NULL
    DROP TABLE kots
GO
