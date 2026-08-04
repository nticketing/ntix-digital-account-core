-- ============================================================
-- EXECUÇÃO: Criação de Conta
-- ============================================================
INSERT INTO [truth].[balance] ([AccountId]) VALUES ('1D34E301-5F02-4522-ACB6-04AB1F649E2A');

-- ============================================================
-- EXECUÇÃO: truth.credit_account_balance
-- ============================================================
DECLARE @AccountId_Credit     UNIQUEIDENTIFIER = '1D34E301-5F02-4522-ACB6-04AB1F649E2A';
DECLARE @Amount_Credit        DECIMAL(18, 2)   = 100.00;
DECLARE @TransactionId_Credit UNIQUEIDENTIFIER = NEWID(); 
DECLARE @CorrelationId_Credit UNIQUEIDENTIFIER = NEWID();
DECLARE @OperationId_Credit   UNIQUEIDENTIFIER = NEWID();
DECLARE @Description_Credit   VARCHAR(255)     = 'Crédito de teste via SSMS';
DECLARE @StatusCode_Credit    INT;

EXEC truth.credit_account_balance
    @AccountId      = @AccountId_Credit,
    @Amount         = @Amount_Credit,
    @TransactionId  = @TransactionId_Credit,
    @CorrelationId  = @CorrelationId_Credit,
    @OperationId    = @OperationId_Credit,
    @Description    = @Description_Credit,
    @StatusCode     = @StatusCode_Credit OUTPUT;

SELECT
    @StatusCode_Credit AS StatusCode,
    CASE @StatusCode_Credit
        WHEN 0  THEN 'Sucesso'
        WHEN 1  THEN 'Conta não encontrada'
        WHEN 3  THEN 'AccountId inválido'
        WHEN 4  THEN 'TransactionId inválido'
        WHEN 5  THEN 'Transação duplicada (idempotência)'
        WHEN 99 THEN 'Erro inesperado'
        ELSE 'Código desconhecido'
    END AS StatusDescription;
GO


-- ============================================================
-- EXECUÇÃO: truth.debit_account_balance
-- ============================================================
DECLARE @AccountId_Debit     UNIQUEIDENTIFIER = '1D34E301-5F02-4522-ACB6-04AB1F649E2A';
DECLARE @Amount_Debit        DECIMAL(18, 2)   = 50.00;
DECLARE @TransactionId_Debit UNIQUEIDENTIFIER = NEWID();
DECLARE @CorrelationId_Debit UNIQUEIDENTIFIER = NEWID();
DECLARE @OperationId_Debit   UNIQUEIDENTIFIER = NEWID();
DECLARE @Description_Debit   VARCHAR(255)     = 'Débito de teste via SSMS';
DECLARE @StatusCode_Debit    INT;

EXEC truth.debit_account_balance
    @AccountId      = @AccountId_Debit,
    @Amount         = @Amount_Debit,
    @TransactionId  = @TransactionId_Debit,
    @CorrelationId  = @CorrelationId_Debit,
    @OperationId    = @OperationId_Debit,
    @Description    = @Description_Debit,
    @StatusCode     = @StatusCode_Debit OUTPUT;

SELECT
    @StatusCode_Debit AS StatusCode,
    CASE @StatusCode_Debit
        WHEN 0  THEN 'Sucesso'
        WHEN 1  THEN 'Conta não encontrada'
        WHEN 2  THEN 'Saldo insuficiente'
        WHEN 3  THEN 'AccountId ou Amount inválido'
        WHEN 4  THEN 'TransactionId inválido'
        WHEN 5  THEN 'Transação duplicada (idempotência)'
        WHEN 99 THEN 'Erro inesperado'
        ELSE 'Código desconhecido'
    END AS StatusDescription;
GO


-- ============================================================
-- VERIFICAÇÃO PÓS-EXECUÇÃO (opcional)
-- ============================================================
SELECT TOP 10 *
FROM truth.balance
WHERE AccountId = '1D34E301-5F02-4522-ACB6-04AB1F649E2A'
ORDER BY LastModifiedAt DESC;

SELECT TOP 10 *
FROM truth.transactions
WHERE AccountId = '1D34E301-5F02-4522-ACB6-04AB1F649E2A'
ORDER BY OccurredAt DESC;
GO

-- ============================================================
-- CONSULTA DE LANÇAMENTOS EM UM PERÍODO DE MÊS
-- ============================================================
SELECT [Id]
      ,[CorrelationId]
      ,[TransactionId]
      ,[OperationId]
      ,[AccountId]
      ,[Amount]
      ,[Type]
      ,[Description]
      ,[OccurredAt]
      ,[YearMonth]
  FROM [truth].[transactions]
  WITH (INDEX(PK_Transactions_Id))
  WHERE [YearMonth] IN (202608)