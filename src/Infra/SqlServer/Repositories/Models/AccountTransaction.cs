namespace Infra.SqlServer.Repositories.Models;

public sealed record AccountTransactionRecord(
    long TransactionRowId,
    Guid TransactionId,
    Guid CorrelationId,
    Guid OperationId,
    decimal Amount,
    string Type,
    string Description,
    DateTime OccurredAt);
