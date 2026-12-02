SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.COMPANY_EQUIPMENT', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.COMPANY_EQUIPMENT
    (
        EquipmentId INT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_COMPANY_EQUIPMENT PRIMARY KEY,
        EquipmentName NVARCHAR(200) NOT NULL,
        CategoryId INT NULL,
        EquipmentCode NVARCHAR(100) NULL,
        IsConsumable BIT NOT NULL CONSTRAINT DF_COMPANY_EQUIPMENT_IsConsumable DEFAULT(0),
        Unit NVARCHAR(50) NULL,
        Note NVARCHAR(2000) NULL,
        CreatedAt DATETIME NOT NULL CONSTRAINT DF_COMPANY_EQUIPMENT_CreatedAt DEFAULT(GETDATE()),
        CONSTRAINT FK_COMPANY_EQUIPMENT_Category
            FOREIGN KEY (CategoryId) REFERENCES dbo.DEVICE_CATEGORIES(CategoryID)
            ON DELETE SET NULL
    );
END;

IF COL_LENGTH('dbo.DEVICES', 'SourceEquipmentId') IS NULL
BEGIN
    ALTER TABLE dbo.DEVICES ADD SourceEquipmentId INT NULL;
    ALTER TABLE dbo.DEVICES ADD CONSTRAINT FK_DEVICES_CompanyEquipment
        FOREIGN KEY (SourceEquipmentId) REFERENCES dbo.COMPANY_EQUIPMENT(EquipmentId)
        ON DELETE SET NULL;
END;

IF COL_LENGTH('dbo.BACKLOG_TASKS', 'EquipmentId') IS NULL
    ALTER TABLE dbo.BACKLOG_TASKS ADD EquipmentId INT NULL;
IF COL_LENGTH('dbo.BACKLOG_TASKS', 'ConsumablesNote') IS NULL
    ALTER TABLE dbo.BACKLOG_TASKS ADD ConsumablesNote NVARCHAR(1000) NULL;
IF NOT EXISTS
(
    SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_BACKLOG_TASKS_CompanyEquipment'
)
    ALTER TABLE dbo.BACKLOG_TASKS ADD CONSTRAINT FK_BACKLOG_TASKS_CompanyEquipment
        FOREIGN KEY (EquipmentId) REFERENCES dbo.COMPANY_EQUIPMENT(EquipmentId)
        ON DELETE SET NULL;

IF COL_LENGTH('dbo.POWER_REPORTS', 'TaskID') IS NULL
    ALTER TABLE dbo.POWER_REPORTS ADD TaskID INT NULL;
IF COL_LENGTH('dbo.POWER_REPORTS', 'ReadingPeriod') IS NOT NULL
BEGIN
    DECLARE @periodDefault SYSNAME;
    SELECT @periodDefault = dc.name
    FROM sys.default_constraints dc
    WHERE dc.parent_object_id = OBJECT_ID('dbo.POWER_REPORTS')
      AND dc.parent_column_id = COLUMNPROPERTY(OBJECT_ID('dbo.POWER_REPORTS'), 'ReadingPeriod', 'ColumnId');
    IF @periodDefault IS NOT NULL
        EXEC('ALTER TABLE dbo.POWER_REPORTS DROP CONSTRAINT [' + @periodDefault + ']');
    IF EXISTS
    (
        SELECT 1 FROM sys.indexes
        WHERE name = N'UQ_PowerReports_Device_Period'
          AND object_id = OBJECT_ID(N'dbo.POWER_REPORTS')
    )
        DROP INDEX UQ_PowerReports_Device_Period ON dbo.POWER_REPORTS;
    ALTER TABLE dbo.POWER_REPORTS DROP COLUMN ReadingPeriod;
END;
IF OBJECT_ID(N'dbo.READING_PERIODS', N'U') IS NOT NULL
    DROP TABLE dbo.READING_PERIODS;

IF NOT EXISTS
(
    SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_PowerReports_Task'
)
    ALTER TABLE dbo.POWER_REPORTS ADD CONSTRAINT FK_PowerReports_Task
        FOREIGN KEY (TaskID) REFERENCES dbo.BACKLOG_TASKS(TaskID);

UPDATE dbo.POWER_REPORTS SET ConfirmStatus = N'Đã xác nhận'
WHERE ConfirmStatus <> N'Đã xác nhận' OR ConfirmStatus IS NULL;

COMMIT TRANSACTION;
