using Infra.SqlServer.Repositories.Models;

namespace Infra.SqlServer.Repositories.Interfaces;

public interface ICreditAccountTransactionRepository
{
    public Task<CreditAccountResult> CreditAsync(CreditAccountRequest request, CancellationToken cancellationToken = default);
}
