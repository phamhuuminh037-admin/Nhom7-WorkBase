USE [StationOpDB];
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRANSACTION;

BEGIN TRY

    PRINT '========================================';
    PRINT 'RESET PRODUCTION DATA';
    PRINT 'GIU LAI: STATIONS + USERS';
    PRINT '========================================';


    ----------------------------------------------------------
    -- 1. BILLING RECORDS
    ----------------------------------------------------------
    PRINT '1/9 - CARRIER_BILLING_RECORDS';

    DELETE FROM dbo.CARRIER_BILLING_RECORDS;


    ----------------------------------------------------------
    -- 2. BACKLOG TASKS
    ----------------------------------------------------------
    PRINT '2/9 - BACKLOG_TASKS';

    DELETE FROM dbo.BACKLOG_TASKS;


    ----------------------------------------------------------
    -- 3. MAINTENANCE LOGS
    ----------------------------------------------------------
    PRINT '3/9 - MAINTENANCE_LOGS';

    DELETE FROM dbo.MAINTENANCE_LOGS;


    ----------------------------------------------------------
    -- 4. POWER REPORTS
    ----------------------------------------------------------
    PRINT '4/9 - POWER_REPORTS';

    DELETE FROM dbo.POWER_REPORTS;


    ----------------------------------------------------------
    -- 5. READING PERIODS
    ----------------------------------------------------------
    PRINT '5/9 - READING_PERIODS';

    DELETE FROM dbo.READING_PERIODS;


    ----------------------------------------------------------
    -- 6. CARRIER CONTRACTS
    ----------------------------------------------------------
    PRINT '6/9 - CARRIER_CONTRACTS';

    DELETE FROM dbo.CARRIER_CONTRACTS;


    ----------------------------------------------------------
    -- 7. DEVICES
    ----------------------------------------------------------
    PRINT '7/9 - DEVICES';

    DELETE FROM dbo.DEVICES;


    ----------------------------------------------------------
    -- 8. CARRIERS
    ----------------------------------------------------------
    PRINT '8/9 - CARRIERS';

    DELETE FROM dbo.CARRIERS;


    ----------------------------------------------------------
    -- 9. DEVICE CATEGORIES
    ----------------------------------------------------------
    PRINT '9/9 - DEVICE_CATEGORIES';

    DELETE FROM dbo.DEVICE_CATEGORIES;


    ----------------------------------------------------------
    -- KHONG DUOC XOA:
    --
    -- dbo.STATIONS
    -- dbo.USERS
    ----------------------------------------------------------


    ----------------------------------------------------------
    -- KIEM TRA
    ----------------------------------------------------------

    PRINT '';
    PRINT '========================================';
    PRINT 'KIEM TRA SAU RESET';
    PRINT '========================================';

    SELECT
        'STATIONS' AS TableName,
        COUNT(*) AS RecordCount
    FROM dbo.STATIONS

    UNION ALL

    SELECT
        'USERS',
        COUNT(*)
    FROM dbo.USERS

    UNION ALL

    SELECT
        'DEVICES',
        COUNT(*)
    FROM dbo.DEVICES

    UNION ALL

    SELECT
        'DEVICE_CATEGORIES',
        COUNT(*)
    FROM dbo.DEVICE_CATEGORIES

    UNION ALL

    SELECT
        'CARRIERS',
        COUNT(*)
    FROM dbo.CARRIERS

    UNION ALL

    SELECT
        'CARRIER_CONTRACTS',
        COUNT(*)
    FROM dbo.CARRIER_CONTRACTS

    UNION ALL

    SELECT
        'CARRIER_BILLING_RECORDS',
        COUNT(*)
    FROM dbo.CARRIER_BILLING_RECORDS

    UNION ALL

    SELECT
        'POWER_REPORTS',
        COUNT(*)
    FROM dbo.POWER_REPORTS

    UNION ALL

    SELECT
        'READING_PERIODS',
        COUNT(*)
    FROM dbo.READING_PERIODS

    UNION ALL

    SELECT
        'BACKLOG_TASKS',
        COUNT(*)
    FROM dbo.BACKLOG_TASKS

    UNION ALL

    SELECT
        'MAINTENANCE_LOGS',
        COUNT(*)
    FROM dbo.MAINTENANCE_LOGS;


    ----------------------------------------------------------
    -- KIEM TRA BAT BUOC:
    -- STATIONS + USERS PHAI CON DU LIEU
    ----------------------------------------------------------

    IF NOT EXISTS (SELECT 1 FROM dbo.STATIONS)
        THROW 51000, 'LOI: STATIONS dang bi rong!', 1;

    IF NOT EXISTS (SELECT 1 FROM dbo.USERS)
        THROW 51001, 'LOI: USERS dang bi rong!', 1;


    ----------------------------------------------------------
    -- NEU CHAY DEN DAY:
    -- Tat ca du lieu nghiep vu da duoc xoa
    -- STATIONS + USERS van con
    ----------------------------------------------------------

    COMMIT TRANSACTION;

    PRINT '';
    PRINT '========================================';
    PRINT 'RESET THANH CONG';
    PRINT 'STATIONS + USERS DUOC GIU NGUYEN';
    PRINT '========================================';

END TRY

BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    PRINT '';
    PRINT '========================================';
    PRINT 'RESET THAT BAI';
    PRINT 'DATABASE DA ROLLBACK';
    PRINT '========================================';

    THROW;

END CATCH;
GO