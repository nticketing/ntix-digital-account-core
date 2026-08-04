using Infra.SqlServer.Connection.Configuration;
using Infra.SqlServer.Connection.Interfaces;
using Microsoft.Data.SqlClient;
using System.Data;

namespace Infra.SqlServer.Connection;

public sealed class SqlServerConnectionManager : ISqlServerConnectionManager
{
    private readonly SqlServerConfiguration _configuration;

    public SqlServerConnectionManager(SqlServerConfiguration configuration)
    {
        _configuration = configuration;
    }

    private readonly SemaphoreSlim _connectionLock = new SemaphoreSlim(_connectionMaxAccessLockCount);
    private const int _connectionMaxAccessLockCount = 1;

    private SqlConnection? _connection;
    public async Task<SqlConnection> TryConnectionAsync(CancellationToken cancellationToken = default)
    {
        if (_connection != null && _connection.State == ConnectionState.Open)
            return _connection;

        await _connectionLock.WaitAsync();

        try
        {
            _connection?.DisposeAsync();
            _connection = null;

            _connection = new SqlConnection(_configuration.ConnectionString);
            await _connection.OpenAsync(cancellationToken);

            return _connection;
        }
        finally
        {
            _connectionLock.Release();
        }
    }
}
