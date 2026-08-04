using Microsoft.Data.SqlClient;

namespace Infra.SqlServer.Connection.Interfaces;

public interface ISqlServerConnectionManager
{
    public Task<SqlConnection> TryConnectionAsync(CancellationToken cancellationToken = default);
}
