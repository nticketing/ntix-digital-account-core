using Infra.SqlServer.Repositories.Data;
using Microsoft.Data.SqlClient;
using System.Data;
using System.Data.Common;
using System.Transactions;

namespace Infra.SqlServer.Repositories;

public sealed class CreditAccountTransactionRepository
{
    private readonly SqlConnection _sqlConnection;

    public CreditAccountTransactionRepository()
    {
        _sqlConnection = new SqlConnection(string.Empty);
    }

    public async Task<CreditAccountResult> CreditAsync(CreditAccountRequest request, CancellationToken cancellationToken = default)
    {
        await _sqlConnection.OpenAsync(cancellationToken);

        await using var command = _sqlConnection.CreateCommand();
        command.AddProcedureConfiguration();
        command.AddParameters(request);

        await using var reader = await command
            .ExecuteReaderAsync(cancellationToken)
            .ConfigureAwait(false);

        var statusCodeParameter = new SqlParameter("@StatusCode", SqlDbType.Int)
        {
            Direction = ParameterDirection.Output
        };
        command.Parameters.Add(statusCodeParameter);

        AccountBalanceSnapshot? balance = null;
        AccountTransactionRecord? transaction = null;

        if (await reader.ReadAsync(cancellationToken).ConfigureAwait(false))
        {
            var statusCode = (CreditAccountStatusCode)(int)statusCodeParameter.Value!;

            if (statusCode == CreditAccountStatusCode.Success)
            {
                balance = MapBalance(reader);
                transaction = MapTransaction(reader);

                return new CreditAccountResult(statusCode, balance, transaction);
            }

            return new CreditAccountResult(statusCode);
        }

        throw new NotImplementedException();
    }

    private static AccountBalanceSnapshot MapBalance(SqlDataReader reader) => new(
        BalanceId: reader.GetInt64(reader.GetOrdinal("BalanceId")),
        AccountId: reader.GetGuid(reader.GetOrdinal("AccountId")),
        OldBalance: reader.GetDecimal(reader.GetOrdinal("OldBalance")),
        CurrentBalance: reader.GetDecimal(reader.GetOrdinal("CurrentBalance")),
        Version: reader.GetInt64(reader.GetOrdinal("Version")),
        LastModifiedAt: reader.GetDateTime(reader.GetOrdinal("LastModifiedAt")));

    private static AccountTransactionRecord MapTransaction(SqlDataReader reader) => new(
        TransactionRowId: reader.GetInt64(reader.GetOrdinal("TransactionRowId")),
        TransactionId: reader.GetGuid(reader.GetOrdinal("TransactionId")),
        CorrelationId: reader.GetGuid(reader.GetOrdinal("CorrelationId")),
        OperationId: reader.GetGuid(reader.GetOrdinal("OperationId")),
        Amount: reader.GetDecimal(reader.GetOrdinal("Amount")),
        Type: reader.GetString(reader.GetOrdinal("Type")),
        Description: reader.GetString(reader.GetOrdinal("Description")),
        OccurredAt: reader.GetDateTime(reader.GetOrdinal("OccurredAt")));
}

internal static class CreditAccountTransactionRepositoryExtensions
{
    internal static void AddProcedureConfiguration(this SqlCommand command)
    {
        const string CreditProcedureName = "truth.credit_account_balance";

        command.CommandType = CommandType.StoredProcedure;
        command.CommandText = CreditProcedureName;
    }

    internal static void AddParameters(this SqlCommand command, CreditAccountRequest request)
    {
        command.Parameters.Add(new SqlParameter("@AccountId", SqlDbType.UniqueIdentifier)
        {
            Value = request.AccountId
        });
        command.Parameters.Add(new SqlParameter("@Amount", SqlDbType.Decimal)
        {
            Precision = 18,
            Scale = 2,
            Value = request.Amount
        });
        command.Parameters.Add(new SqlParameter("@TransactionId", SqlDbType.UniqueIdentifier)
        {
            Value = request.TransactionId
        });
        command.Parameters.Add(new SqlParameter("@CorrelationId", SqlDbType.UniqueIdentifier)
        {
            Value = request.CorrelationId
        });
        command.Parameters.Add(new SqlParameter("@OperationId", SqlDbType.UniqueIdentifier)
        {
            Value = request.OperationId
        });
        command.Parameters.Add(new SqlParameter("@Description", SqlDbType.VarChar, 255)
        {
            Value = request.Description
        });
    }
}