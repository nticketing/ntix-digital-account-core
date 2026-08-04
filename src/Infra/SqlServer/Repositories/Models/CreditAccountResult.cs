namespace Infra.SqlServer.Repositories.Models;

public sealed record CreditAccountResult(
    CreditAccountStatusCode StatusCode,
    AccountBalanceSnapshot? Balance = null,
    AccountTransactionRecord? Transaction = null)
{
    public bool IsSuccess => StatusCode == CreditAccountStatusCode.Success;
}
