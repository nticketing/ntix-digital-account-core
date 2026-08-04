namespace Infra.SqlServer.Repositories.Data;

public enum CreditAccountStatusCode
{
    Success = 0,
    AccountNotFound = 1,
    InvalidAccountId = 3,
    InvalidTransactionId = 4,
    DuplicateTransaction = 5
}
