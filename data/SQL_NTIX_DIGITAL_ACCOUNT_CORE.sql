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

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UK_Balance_Account_Id')
BEGIN
	CREATE UNIQUE NONCLUSTERED INDEX UK_Balance_Account_Id ON truth.balance (AccountId) INCLUDE ([Id], [CreatedAt], [LastModifiedAt], [CurrentBalance], [Version]);
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.partition_functions WHERE name = 'PF_Transactions_YearMonth')
BEGIN
    DECLARE @MonthsAhead INT = 60;
    DECLARE @Boundaries NVARCHAR(MAX) = '';
    DECLARE @i INT = 0;
    DECLARE @CurrentYM INT;

    WHILE @i <= @MonthsAhead
    BEGIN
        SET @CurrentYM = YEAR(DATEADD(MONTH, @i, SYSUTCDATETIME())) * 100
                        + MONTH(DATEADD(MONTH, @i, SYSUTCDATETIME()));

        SET @Boundaries += CASE WHEN @i = 0 THEN '' ELSE ', ' END + CAST(@CurrentYM AS VARCHAR(6));
        SET @i += 1;
    END;

    DECLARE @Sql NVARCHAR(MAX) = N'
    CREATE PARTITION FUNCTION PF_Transactions_YearMonth (INT)
    AS RANGE RIGHT FOR VALUES (' + @Boundaries + N');';

    EXEC sp_executesql @Sql;
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.partition_schemes WHERE name = 'PS_Transactions_YearMonth')
BEGIN
    CREATE PARTITION SCHEME PS_Transactions_YearMonth
    AS PARTITION PF_Transactions_YearMonth
    ALL TO ([PRIMARY]);
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'transactions' AND schema_id = SCHEMA_ID('truth'))
BEGIN
    CREATE TABLE truth.transactions(
        [Id] BIGINT IDENTITY(1,1) NOT NULL, -- ID Incremental de Lançamento de Transação da Conta Digital,
        [CorrelationId] UNIQUEIDENTIFIER NOT NULL, -- ID de Correlacionamento com a Operação do Produto,
        [TransactionId] UNIQUEIDENTIFIER NOT NULL, -- ID Único de Identificação do Lançamento de Transação para a Conta,
        [OperationId] UNIQUEIDENTIFIER NOT NULL, -- ID de Identificação da Operação de Lançamento,
        [AccountId] UNIQUEIDENTIFIER NOT NULL, -- ID de Identificação da Conta Digital,
        [Amount] DECIMAL(18, 2) NOT NULL, -- Valor do Lançamento da Transação
        [Balance] DECIMAL(18, 2) NOT NULL, -- Valor do Saldo do Cliente Atual, após o Lançamento da transação
        [Type] VARCHAR(10) NOT NULL, -- Tipo da Operação (CREDIT, DEBIT)
        [Description] VARCHAR(255) NOT NULL, -- Descrição do Lançamento
        [OccurredAt] DATETIME2(7) NOT NULL CONSTRAINT DF_PersistedAt DEFAULT SYSUTCDATETIME(), -- Data/Hora do Lançamento da Conta Digital
        [YearMonth] AS (YEAR([OccurredAt]) * 100 + MONTH([OccurredAt])) PERSISTED NOT NULL,
        CONSTRAINT PK_Transactions_Id PRIMARY KEY CLUSTERED (YearMonth, OccurredAt, Id)
    )
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UK_Transactions_TransactionId')
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX UK_Transactions_TransactionId ON truth.transactions(TransactionId) INCLUDE ([Id], [CorrelationId], [OperationId], [AccountId], [Amount], [Type], [Description], [OccurredAt]);
END;
GO

CREATE OR ALTER PROCEDURE truth.credit_account_balance
    @AccountId      UNIQUEIDENTIFIER,
    @Amount         DECIMAL(18, 2),
    @TransactionId  UNIQUEIDENTIFIER,
    @CorrelationId  UNIQUEIDENTIFIER,
    @OperationId    UNIQUEIDENTIFIER,
    @Description    VARCHAR(255) = 'Crédito em conta',
    @StatusCode     INT OUTPUT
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

    IF @TransactionId IS NULL
    BEGIN
        SET @StatusCode = 4;
        RETURN;
    END

    -- Idempotência: evita processar duas vezes o mesmo lançamento
    -- (a UK_Transactions_TransactionId já protege no banco, mas aqui
    -- retornamos um StatusCode de negócio ao invés de propagar um erro de constraint)
    IF EXISTS (SELECT 1 FROM truth.transactions WITH (INDEX(UK_Transactions_TransactionId)) WHERE TransactionId = @TransactionId)
    BEGIN
        SET @StatusCode = 5;
        RETURN;
    END

    DECLARE @BalanceResult TABLE (
        Id             BIGINT,
        AccountId      UNIQUEIDENTIFIER,
        CreatedAt      DATETIME2(7),
        LastModifiedAt DATETIME2(7),
        OldBalance     DECIMAL(18, 2),
        CurrentBalance DECIMAL(18, 2),
        Version        BIGINT
    );

    DECLARE @TransactionResult TABLE (
        Id             BIGINT,
        TransactionId  UNIQUEIDENTIFIER,
        CorrelationId  UNIQUEIDENTIFIER,
        OperationId    UNIQUEIDENTIFIER,
        AccountId      UNIQUEIDENTIFIER,
        Amount         DECIMAL(18, 2),
        Type           VARCHAR(20),
        Description    VARCHAR(255),
        OccurredAt      DATETIME2(7)
    );

    BEGIN TRY
        BEGIN TRANSACTION;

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
        INTO @BalanceResult
        WHERE AccountId = @AccountId;

        IF @@ROWCOUNT = 0
        BEGIN
            SET @StatusCode = 1;
            ROLLBACK TRANSACTION;
            RETURN;
        END

        DECLARE @NewBalance DECIMAL(18, 2);
        SELECT @NewBalance = CurrentBalance FROM @BalanceResult;

        INSERT INTO truth.transactions
        (
            CorrelationId,
            TransactionId,
            OperationId,
            AccountId,
            Amount,
            Balance,
            Type,
            Description
        )
        OUTPUT
            inserted.Id,
            inserted.TransactionId,
            inserted.CorrelationId,
            inserted.OperationId,
            inserted.AccountId,
            inserted.Amount,
            inserted.Type,
            inserted.Description,
            inserted.OccurredAt
        INTO @TransactionResult
        VALUES
        (
            @CorrelationId,
            @TransactionId,
            @OperationId,
            @AccountId,
            @Amount,
            @NewBalance,
            'CREDIT',
            @Description
        );

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        SET @StatusCode = 99;
        THROW;
    END CATCH

    SELECT
        b.Id            AS BalanceId,
        b.AccountId,
        b.OldBalance,
        b.CurrentBalance,
        b.Version,
        b.LastModifiedAt,
        t.Id            AS TransactionRowId,
        t.TransactionId,
        t.CorrelationId,
        t.OperationId,
        t.Amount,
        t.Type,
        t.Description,
        t.OccurredAt 
    FROM @BalanceResult b
    CROSS JOIN @TransactionResult t;
    RETURN;
END;
GO

CREATE OR ALTER PROCEDURE truth.debit_account_balance
    @AccountId      UNIQUEIDENTIFIER,
    @Amount         DECIMAL(18, 2),
    @TransactionId  UNIQUEIDENTIFIER,
    @CorrelationId  UNIQUEIDENTIFIER,
    @OperationId    UNIQUEIDENTIFIER,
    @Description    VARCHAR(255) = 'Débito em conta',
    @StatusCode     INT OUTPUT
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

    IF @Amount IS NULL OR @Amount <= 0
    BEGIN
        SET @StatusCode = 3;
        RETURN;
    END

    IF @TransactionId IS NULL
    BEGIN
        SET @StatusCode = 4;
        RETURN;
    END

    -- Idempotência: evita processar duas vezes o mesmo lançamento
    IF EXISTS (SELECT 1 FROM truth.transactions WHERE TransactionId = @TransactionId)
    BEGIN
        SET @StatusCode = 5;
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @CurrentBalance DECIMAL(18, 2);

        SELECT
            @CurrentBalance = b.CurrentBalance
        FROM truth.balance AS b WITH (INDEX(UK_Balance_Account_Id), UPDLOCK, ROWLOCK, HOLDLOCK)
        WHERE b.AccountId = @AccountId;

        IF @@ROWCOUNT = 0
        BEGIN
            SET @StatusCode = 1;
            ROLLBACK TRANSACTION;
            RETURN;
        END

        IF @CurrentBalance < @Amount
        BEGIN
            SET @StatusCode = 2;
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

        DECLARE @NewBalance DECIMAL(18, 2);
        SELECT @NewBalance = CurrentBalance FROM @Result;

        INSERT INTO truth.transactions
        (
            CorrelationId,
            TransactionId,
            OperationId,
            AccountId,
            Amount,
            Balance,
            Type,
            Description
        )
        VALUES
        (
            @CorrelationId,
            @TransactionId,
            @OperationId,
            @AccountId,
            @Amount,
            @NewBalance,
            'DEBIT',
            @Description
        );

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