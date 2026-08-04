using Infra.SqlServer.Repositories.Interfaces;
using Infra.SqlServer.Repositories.Models;
using Microsoft.AspNetCore.Mvc;

namespace WebApi.Controllers.TransactionsContext;

[Route("api/v1/transactions")]
[ApiController]
public sealed class TransactionsController : ControllerBase
{
    [HttpPost]
    [Route("credit")]
    public async Task<IActionResult> CreateCreditTransactionAsync(
        [FromServices] ICreditAccountTransactionRepository transactionRepository,
        [FromBody] CreditAccountRequest request,
        CancellationToken cancellationToken = default)
    {
        var result = await transactionRepository.CreditAsync(request, cancellationToken);

        if (result.IsSuccess)
            return NoContent();

        return BadRequest();
    }
}
