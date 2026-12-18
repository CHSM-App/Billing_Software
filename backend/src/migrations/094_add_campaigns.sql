-- Migration 094: owner-created campaigns, saved as drafts. Sending comes later.
IF OBJECT_ID('campaigns', 'U') IS NULL
CREATE TABLE campaigns (
    id          UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_campaigns_id DEFAULT NEWID() PRIMARY KEY,
    business_id UNIQUEIDENTIFIER NOT NULL,
    name        NVARCHAR(100)    NOT NULL,
    message     NVARCHAR(500)    NOT NULL,
    audience    NVARCHAR(20)     NOT NULL,           -- all | regular | lapsed
    status      NVARCHAR(20)     NOT NULL CONSTRAINT DF_campaigns_status DEFAULT 'draft',
    created_at  DATETIME2        NOT NULL CONSTRAINT DF_campaigns_created DEFAULT GETUTCDATE(),
    CONSTRAINT FK_campaigns_business FOREIGN KEY (business_id) REFERENCES businesses (id)
)
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_campaigns_business')
CREATE INDEX IX_campaigns_business ON campaigns (business_id, created_at DESC)
GO
