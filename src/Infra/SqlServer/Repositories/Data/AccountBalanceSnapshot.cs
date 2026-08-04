namespace Infra.SqlServer.Repositories.Data;

public sealed record AccountBalanceSnapshot(
    long BalanceId,
    Guid AccountId,
    decimal OldBalance,
    decimal CurrentBalance,
    long Version,
    DateTime LastModifiedAt);
