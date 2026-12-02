SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.DEVICE_PARTNERS', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DEVICE_PARTNERS
    (
        DevicePartnerId INT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_DEVICE_PARTNERS PRIMARY KEY,
        StationID INT NOT NULL,
        CarrierId INT NOT NULL,
        DeviceID INT NOT NULL,
        CarrierStationCode NVARCHAR(50) NOT NULL,
        Note NVARCHAR(500) NULL,
        CreatedAt DATETIME NOT NULL
            CONSTRAINT DF_DEVICE_PARTNERS_CreatedAt DEFAULT (GETDATE()),
        CONSTRAINT UQ_DEVICE_PARTNERS_DeviceID UNIQUE (DeviceID),
        CONSTRAINT FK_DevicePartners_Station
            FOREIGN KEY (StationID) REFERENCES dbo.STATIONS(StationID),
        CONSTRAINT FK_DevicePartners_Carrier
            FOREIGN KEY (CarrierId) REFERENCES dbo.CARRIERS(CarrierId),
        CONSTRAINT FK_DevicePartners_Device
            FOREIGN KEY (DeviceID) REFERENCES dbo.DEVICES(DeviceID)
            ON DELETE CASCADE
    );
END;

IF OBJECT_ID(N'dbo.CARRIER_CONTRACTS', N'U') IS NOT NULL
BEGIN
    ;WITH RankedContracts AS
    (
        SELECT
            cc.StationID,
            cc.CarrierId,
            cc.DeviceID,
            cc.CarrierStationCode,
            cc.Note,
            cc.CreatedAt,
            ROW_NUMBER() OVER (PARTITION BY cc.DeviceID ORDER BY cc.ContractId DESC) AS RowNumber
        FROM dbo.CARRIER_CONTRACTS AS cc
        JOIN dbo.DEVICES AS d
          ON d.DeviceID = cc.DeviceID
         AND d.StationID = cc.StationID
        WHERE cc.DeviceID IS NOT NULL
    )
    INSERT INTO dbo.DEVICE_PARTNERS
        (StationID, CarrierId, DeviceID, CarrierStationCode, Note, CreatedAt)
    SELECT
        rc.StationID,
        rc.CarrierId,
        rc.DeviceID,
        LEFT(rc.CarrierStationCode, 50),
        LEFT(rc.Note, 500),
        rc.CreatedAt
    FROM RankedContracts AS rc
    WHERE rc.RowNumber = 1
      AND NOT EXISTS
      (
          SELECT 1
          FROM dbo.DEVICE_PARTNERS AS dp
          WHERE dp.DeviceID = rc.DeviceID
      );

    IF OBJECT_ID(N'dbo.CARRIER_CONTRACT_APPENDICES', N'U') IS NOT NULL
        DROP TABLE dbo.CARRIER_CONTRACT_APPENDICES;
    IF OBJECT_ID(N'dbo.CARRIER_BILLING_RECORDS', N'U') IS NOT NULL
        DROP TABLE dbo.CARRIER_BILLING_RECORDS;

    DROP TABLE dbo.CARRIER_CONTRACTS;
END;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.indexes
    WHERE name = N'IX_DEVICE_PARTNERS_CarrierId'
      AND object_id = OBJECT_ID(N'dbo.DEVICE_PARTNERS')
)
    CREATE INDEX IX_DEVICE_PARTNERS_CarrierId
        ON dbo.DEVICE_PARTNERS (CarrierId);

COMMIT TRANSACTION;
