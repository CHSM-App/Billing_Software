-- Migration 095: a held order's short Order no. (Order #12), daily per
-- business. A draft no longer takes a bill number (it is drawn when the bill
-- is settled), so this is what the kitchen, the QR page and Open Orders show.
IF COL_LENGTH('bills', 'order_no') IS NULL
    ALTER TABLE bills ADD order_no INT NULL
GO
