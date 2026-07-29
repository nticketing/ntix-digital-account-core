IF NOT EXISTS (SELECT * FROM sys.databases WHERE name = 'SQL_NTIX_DIGITAL_ACCOUNT_CORE')
BEGIN
	CREATE DATABASE [SQL_NTIX_DIGITAL_ACCOUNT_CORE]
END;
GO

USE [SQL_NTIX_DIGITAL_ACCOUNT_CORE];
GO


IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'truth')
BEGIN
	EXEC('CREATE SCHEMA [truth]');
END

IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'ntix_digital_account_core_user')
BEGIN
	CREATE LOGIN ntix_digital_account_core_user WITH PASSWORD = 'yPm4N0sGZDH8562p76g72LuYwxV75ee2';
	CREATE USER ntix_digital_account_core_user FOR LOGIN ntix_digital_account_core_user;
	GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE ON SCHEMA::truth TO ntix_digital_account_core_user;
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'balance' AND schema_id = SCHEMA_ID('truth'))  
BEGIN   
	CREATE TABLE truth.balance (
		[Id] BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Balance_Id PRIMARY KEY CLUSTERED, -- ID Incremental do Saldo no Banco de Dados
		[AccountId] UNIQUEIDENTIFIER NOT NULL, -- ID de Identificação da Conta Digital
		[CreatedAt] DATETIME2(7) NOT NULL DEFAULT SYSUTCDATETIME(), -- Horário de Persistência do Primeiro Registro de Saldo
		[LastModifiedAt] DATETIME2(7) NOT NULL DEFAULT SYSUTCDATETIME(), -- Horário da Última Mudança de Atualização de Saldo
		[CurrentBalance] DECIMAL(18, 2) NOT NULL DEFAULT 0, -- Saldo Atualizado da Conta Digital,
		[Version] BIGINT NOT NULL DEFAULT 0 -- Número de Atualizações, Versão do Saldo
	);
END;  
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UK_Balance_AccountId')
BEGIN
	CREATE UNIQUE INDEX UK_Balance_Account_Id ON truth.balance (AccountId) INCLUDE ([Id], [CreatedAt], [LastModifiedAt], [CurrentBalance], [Version]);
END;
GO

CREATE OR ALTER PROCEDURE truth.credit_account_balance
    @AccountId UNIQUEIDENTIFIER,
    @Amount DECIMAL(18, 2),
    @StatusCode INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
	SET XACT_ABORT ON;

	SET @StatusCode = 0;

	IF @AccountId IS NULL
    BEGIN
        SET @StatusCode = 3;
        RETURN;
    END

     DECLARE @Result TABLE (
        Id             BIGINT,
        AccountId      UNIQUEIDENTIFIER,
        CreatedAt      DATETIME2(7),
        LastModifiedAt DATETIME2(7),
        OldBalance     DECIMAL(18 , 2),
        CurrentBalance DECIMAL(18, 2),
        Version        BIGINT
    );

	UPDATE truth.balance
    SET
        CurrentBalance  = CurrentBalance + @Amount,
        Version         = Version + 1,
        LastModifiedAt  = SYSUTCDATETIME()
    OUTPUT
        inserted.Id,
        inserted.AccountId,
        inserted.CreatedAt,
        inserted.LastModifiedAt,
        deleted.CurrentBalance,
        inserted.CurrentBalance,
        inserted.Version
    INTO @Result
    WHERE AccountId = @AccountId;
 
    SELECT * FROM @Result;
END;
GO


CREATE OR ALTER PROCEDURE truth.debit_account_balance
	@AccountId UNIQUEIDENTIFIER,
	@Amount DECIMAL(18, 2),
	@StatusCode INT OUTPUT
AS
BEGIN
	SET NOCOUNT ON;
	SET XACT_ABORT ON;

	SET @StatusCode = 0;

	IF @AccountId IS NULL
    BEGIN
        SET @StatusCode    = 3;
        RETURN;
    END
 
    IF @Amount IS NULL OR @Amount <= 0
    BEGIN
        SET @StatusCode    = 3;
        RETURN;
    END

	BEGIN TRY
		BEGIN TRANSACTION;

		DECLARE @CurrentBalance DECIMAL(18, 2)

		SELECT
            @CurrentBalance = b.CurrentBalance
        FROM truth.balance AS b WITH (UPDLOCK, ROWLOCK, HOLDLOCK)
        WHERE b.AccountId = @AccountId;

		IF @@ROWCOUNT = 0
        BEGIN
            SET @StatusCode    = 1;
            ROLLBACK TRANSACTION;
            RETURN;
        END

		IF @CurrentBalance < @Amount
        BEGIN
            SET @StatusCode    = 2;
            ROLLBACK TRANSACTION;
            RETURN;
        END

        DECLARE @Result TABLE (
            Id             BIGINT,
            AccountId      UNIQUEIDENTIFIER,
            CreatedAt      DATETIME2(7),
            LastModifiedAt DATETIME2(7),
            OldBalance     DECIMAL(18, 2),
            CurrentBalance DECIMAL(18, 2),
            Version        BIGINT
        );

		UPDATE truth.balance
        SET
            CurrentBalance  = CurrentBalance - @Amount,
            Version         = Version + 1,
            LastModifiedAt  = SYSUTCDATETIME()
        OUTPUT
            inserted.Id,
            inserted.AccountId,
            inserted.CreatedAt,
            inserted.LastModifiedAt,
            deleted.CurrentBalance,
            inserted.CurrentBalance,
            inserted.Version
        INTO @Result
        WHERE AccountId = @AccountId;
 
        COMMIT TRANSACTION;

        SELECT * FROM @Result;
	END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
 
        SET @StatusCode = 99;
    END CATCH
END;
GO