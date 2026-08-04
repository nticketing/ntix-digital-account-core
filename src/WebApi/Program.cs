
using Infra.SqlServer;

namespace WebApi;

public sealed class Program
{
    public static void Main(string[] args)
    {
        var builder = WebApplication.CreateBuilder(args);

        builder.Services.AddControllers();

        builder.Services
            .AddSqlServerData(builder.Configuration)
            .AddRepositories();

        var app = builder.Build();

        app.MapControllers();
        app.Run();
    }
}
