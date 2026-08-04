namespace Infra.SqlServer.Repositories.Models;

public sealed record CreditAccountRequest(
    Guid AccountId,
    decimal Amount,
    Guid TransactionId,
    Guid CorrelationId,
    Guid OperationId,
    string Description = "Crédito em conta");
