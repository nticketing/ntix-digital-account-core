namespace Domain.BoundedContext;

public sealed record Balance(decimal CurrentBalance, DateTimeOffset CreatedAt, DateTimeOffset LastModifiedAt, long Version, Guid AccountId);
