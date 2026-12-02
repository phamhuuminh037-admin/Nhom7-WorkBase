-- Run against StationOpDB. Safe to run more than once.
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
BEGIN TRANSACTION;

IF COL_LENGTH('dbo.USERS', 'Email') IS NULL
    ALTER TABLE [dbo].[USERS] ADD [Email] nvarchar(255) NULL;

IF COL_LENGTH('dbo.USERS', 'PasswordResetTokenHash') IS NULL
    ALTER TABLE [dbo].[USERS] ADD [PasswordResetTokenHash] varchar(64) NULL;

IF COL_LENGTH('dbo.USERS', 'PasswordResetTokenExpiresAt') IS NULL
    ALTER TABLE [dbo].[USERS] ADD [PasswordResetTokenExpiresAt] datetime2(7) NULL;

IF EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = N'IX_USERS_Email'
      AND object_id = OBJECT_ID(N'dbo.USERS')
)
    DROP INDEX [IX_USERS_Email] ON [dbo].[USERS];

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = N'UX_USERS_Email'
      AND object_id = OBJECT_ID(N'dbo.USERS')
)
    EXEC(N'
        CREATE UNIQUE NONCLUSTERED INDEX [UX_USERS_Email]
        ON [dbo].[USERS] ([Email])
        WHERE [Email] IS NOT NULL;
    ');

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = N'UX_USERS_PasswordResetTokenHash'
      AND object_id = OBJECT_ID(N'dbo.USERS')
)
    EXEC(N'
        CREATE UNIQUE NONCLUSTERED INDEX [UX_USERS_PasswordResetTokenHash]
        ON [dbo].[USERS] ([PasswordResetTokenHash])
        WHERE [PasswordResetTokenHash] IS NOT NULL;
    ');

COMMIT TRANSACTION;
