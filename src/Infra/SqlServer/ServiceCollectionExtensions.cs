using Infra.SqlServer.Connection;
using Infra.SqlServer.Connection.Configuration;
using Infra.SqlServer.Connection.Interfaces;
using Infra.SqlServer.Repositories;
using Infra.SqlServer.Repositories.Interfaces;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace Infra.SqlServer;

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddSqlServerData(this IServiceCollection services, IConfiguration configuration)
    {
        var sqlServerConfiguration = configuration.GetRequiredSection(nameof(SqlServerConfiguration)).Get<SqlServerConfiguration>();

        services.AddScoped<ISqlServerConnectionManager, SqlServerConnectionManager>((serviceProvider)
            => new SqlServerConnectionManager(sqlServerConfiguration!));

        return services;
    }

    public static IServiceCollection AddRepositories(this IServiceCollection services)
    {
        services.AddScoped<ICreditAccountTransactionRepository, CreditAccountTransactionRepository>();

        return services;
    }
}
