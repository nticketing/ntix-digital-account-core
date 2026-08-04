namespace Infra.SqlServer.Repositories.Data;

public sealed record CreditAccountResult(
    CreditAccountStatusCode StatusCode,
    AccountBalanceSnapshot? Balance = null,
    AccountTransactionRecord? Transaction = null)
{
    public bool IsSuccess => StatusCode == CreditAccountStatusCode.Success;
}
