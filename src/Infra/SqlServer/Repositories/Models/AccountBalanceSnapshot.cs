namespace Infra.SqlServer.Repositories.Models;

public sealed record AccountBalanceSnapshot(
    long BalanceId,
    Guid AccountId,
    decimal OldBalance,
    decimal CurrentBalance,
    long Version,
    DateTime LastModifiedAt);
