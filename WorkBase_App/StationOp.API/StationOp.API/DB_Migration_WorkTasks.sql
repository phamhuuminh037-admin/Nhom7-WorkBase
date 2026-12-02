SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF COL_LENGTH('dbo.BACKLOG_TASKS', 'Location') IS NULL
    ALTER TABLE dbo.BACKLOG_TASKS ADD Location nvarchar(250) NULL;
IF COL_LENGTH('dbo.BACKLOG_TASKS', 'TaskSubtype') IS NULL
    ALTER TABLE dbo.BACKLOG_TASKS ADD TaskSubtype nvarchar(80) NULL;
IF COL_LENGTH('dbo.BACKLOG_TASKS', 'CreatedByUserId') IS NULL
    ALTER TABLE dbo.BACKLOG_TASKS ADD CreatedByUserId int NULL;
IF COL_LENGTH('dbo.BACKLOG_TASKS', 'AcceptedUserIds') IS NULL
    ALTER TABLE dbo.BACKLOG_TASKS ADD AcceptedUserIds nvarchar(1000) NULL;
EXEC(N'
    UPDATE dbo.BACKLOG_TASKS
    SET Status = N''Mới''
    WHERE Status = N''Chờ xử lý''
      AND ISNULL(AcceptedUserIds, N'''') = N'''';
');
IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID(N'dbo.BACKLOG_TASKS')
      AND name = N'DeviceID'
      AND is_nullable = 0
)
BEGIN
    DECLARE @DeviceForeignKey sysname;
    SELECT @DeviceForeignKey = name
    FROM sys.foreign_keys
    WHERE parent_object_id = OBJECT_ID(N'dbo.BACKLOG_TASKS')
      AND referenced_object_id = OBJECT_ID(N'dbo.DEVICES');
    IF @DeviceForeignKey IS NOT NULL
        EXEC('ALTER TABLE dbo.BACKLOG_TASKS DROP CONSTRAINT [' + @DeviceForeignKey + ']');
    ALTER TABLE dbo.BACKLOG_TASKS ALTER COLUMN DeviceID int NULL;
    IF NOT EXISTS (
        SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_Backlog_Device'
    )
        ALTER TABLE dbo.BACKLOG_TASKS
            ADD CONSTRAINT FK_Backlog_Device FOREIGN KEY (DeviceID) REFERENCES dbo.DEVICES(DeviceID);
END;

IF COL_LENGTH('dbo.BACKLOG_TASKS', 'TaskType') IS NULL
    ALTER TABLE dbo.BACKLOG_TASKS ADD TaskType nvarchar(30) NOT NULL CONSTRAINT DF_BACKLOG_TASKS_TaskType DEFAULT N'Phát sinh';
IF COL_LENGTH('dbo.BACKLOG_TASKS', 'DueAt') IS NULL
    ALTER TABLE dbo.BACKLOG_TASKS ADD DueAt datetime2 NULL;
IF COL_LENGTH('dbo.BACKLOG_TASKS', 'CarrierId') IS NULL
    ALTER TABLE dbo.BACKLOG_TASKS ADD CarrierId int NULL;
IF COL_LENGTH('dbo.BACKLOG_TASKS', 'AssignedUserIds') IS NULL
    ALTER TABLE dbo.BACKLOG_TASKS ADD AssignedUserIds nvarchar(1000) NULL;
IF COL_LENGTH('dbo.BACKLOG_TASKS', 'ReportNote') IS NULL
    ALTER TABLE dbo.BACKLOG_TASKS ADD ReportNote nvarchar(1000) NULL;
IF COL_LENGTH('dbo.BACKLOG_TASKS', 'ReportedByUserId') IS NULL
    ALTER TABLE dbo.BACKLOG_TASKS ADD ReportedByUserId int NULL;

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_BACKLOG_TASKS_Status_DueAt'
      AND object_id = OBJECT_ID(N'dbo.BACKLOG_TASKS')
)
    CREATE NONCLUSTERED INDEX [IX_BACKLOG_TASKS_Status_DueAt]
    ON dbo.BACKLOG_TASKS ([Status], [DueAt]);

UPDATE dbo.BACKLOG_TASKS
SET TaskSubtype =
    CASE
        WHEN TaskType = N'Định kỳ' AND TaskSubtype IS NULL
            THEN N'Chốt chỉ số điện'
        ELSE TaskSubtype
    END;

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_BacklogTasks_Carrier' AND parent_object_id = OBJECT_ID(N'dbo.BACKLOG_TASKS')
)
    ALTER TABLE dbo.BACKLOG_TASKS
        ADD CONSTRAINT FK_BacklogTasks_Carrier FOREIGN KEY (CarrierId) REFERENCES dbo.CARRIERS(CarrierId);

COMMIT TRANSACTION;
