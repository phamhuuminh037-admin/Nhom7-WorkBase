SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF COL_LENGTH('dbo.CARRIERS', 'Note') IS NULL
    ALTER TABLE dbo.CARRIERS ADD Note nvarchar(2000) NULL;

IF OBJECT_ID('dbo.STORED_FILES') IS NULL
BEGIN
    CREATE TABLE dbo.STORED_FILES
    (
        StoredFileId int IDENTITY(1,1) PRIMARY KEY,
        OriginalName nvarchar(255) NOT NULL,
        ContentType varchar(100) NOT NULL,
        RelativePath varchar(500) NOT NULL,
        Size bigint NOT NULL,
        Category varchar(30) NOT NULL,
        EntityType varchar(30) NOT NULL,
        EntityId int NOT NULL,
        Note nvarchar(500) NULL,
        UploadedByUserId int NULL,
        CreatedAt datetime NOT NULL DEFAULT GETDATE()
    );
    CREATE INDEX IX_STORED_FILES_Entity_Created
        ON dbo.STORED_FILES (EntityType, EntityId, CreatedAt DESC);
END;

COMMIT TRANSACTION;
