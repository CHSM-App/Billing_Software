-- Migration 096: Kitchen Order Tickets, issued by the server.
--
-- A KOT is one round sent to the kitchen for a held order (draft): the first
-- one ('new'), more dishes later ('addon'), or dishes taken back ('cancel').
-- kot_items holds what each round sent, signed (− on a cancel), so "already
-- sent" for a bill is SUM(kot_items.quantity) — robust to update-items
-- deleting and re-inserting every bill_items row.
--
-- One device (the KOT printer) prints each KOT once: it claims the row
-- (claimed_at/claimed_by), prints, then sets printed_at. A claim older than
-- 60s is taken over, so a device that died mid-print cannot strand a slip.
IF OBJECT_ID('kots', 'U') IS NULL
CREATE TABLE kots (
    id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_kots_id DEFAULT NEWID() PRIMARY KEY,
    business_id     UNIQUEIDENTIFIER NOT NULL,
    bill_id         UNIQUEIDENTIFIER NOT NULL,
    kot_no          INT              NOT NULL,           -- daily per business; 0 = backfilled below
    business_date   DATE             NOT NULL,           -- the shop's day kot_no counts within
    kind            NVARCHAR(10)     NOT NULL,           -- new | addon | cancel
    reason          NVARCHAR(200)    NULL,               -- why, on a cancel
    created_by      UNIQUEIDENTIFIER NULL,               -- NULL = a QR diner / online customer
    created_at      DATETIME2        NOT NULL CONSTRAINT DF_kots_created DEFAULT GETUTCDATE(),
    claimed_at      DATETIME2        NULL,
    claimed_by      NVARCHAR(64)     NULL,               -- device id of the KOT printer
    printed_at      DATETIME2        NULL,
    failed_at       DATETIME2        NULL,               -- last print attempt failed
    acknowledged_at DATETIME2        NULL,               -- cancel seen on the Kitchen screen
    reprinted_at    DATETIME2        NULL,               -- staff asked for it again; slip says REPRINT
    -- CASCADE: a KOT belongs to its bill (bills are voided, not deleted, so
    -- this only matters when a whole business is removed).
    CONSTRAINT FK_kots_bill FOREIGN KEY (bill_id) REFERENCES bills (id) ON DELETE CASCADE
)
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_kots_bill')
CREATE INDEX IX_kots_bill ON kots (bill_id)
GO
-- The KOT printer's poll: this business's unprinted slips.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_kots_unprinted')
CREATE INDEX IX_kots_unprinted ON kots (business_id, created_at) WHERE printed_at IS NULL
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_kots_number')
CREATE INDEX IX_kots_number ON kots (business_id, business_date, kot_no)
GO

IF OBJECT_ID('kot_items', 'U') IS NULL
CREATE TABLE kot_items (
    id          UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_kot_items_id DEFAULT NEWID() PRIMARY KEY,
    kot_id      UNIQUEIDENTIFIER NOT NULL,
    item_id     UNIQUEIDENTIFIER NULL,
    variant_id  UNIQUEIDENTIFIER NULL,
    item_name   NVARCHAR(200)    NOT NULL,
    quantity    DECIMAL(10,2)    NOT NULL,                -- signed: − on a cancel
    CONSTRAINT FK_kot_items_kot FOREIGN KEY (kot_id) REFERENCES kots (id) ON DELETE CASCADE
)
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_kot_items_kot')
CREATE INDEX IX_kot_items_kot ON kot_items (kot_id)
GO

-- Orders already running when this ships were printed the old way. Record
-- them as sent (and printed), or their next save would reprint everything.
INSERT INTO kots (business_id, bill_id, kot_no, business_date, kind, created_at, printed_at)
SELECT b.business_id, b.id, 0, CAST(GETUTCDATE() AS DATE), 'new', b.created_at, GETUTCDATE()
FROM bills b
WHERE b.status = 'draft'
  AND EXISTS (SELECT 1 FROM bill_items bi WHERE bi.bill_id = b.id)
  AND NOT EXISTS (SELECT 1 FROM kots k WHERE k.bill_id = b.id)
GO
INSERT INTO kot_items (kot_id, item_id, variant_id, item_name, quantity)
SELECT k.id, bi.item_id, bi.variant_id, bi.item_name, bi.quantity
FROM kots k
JOIN bill_items bi ON bi.bill_id = k.bill_id
WHERE k.kot_no = 0
  AND NOT EXISTS (SELECT 1 FROM kot_items x WHERE x.kot_id = k.id)
GO
