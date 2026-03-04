using Microsoft.Azure.Functions.Worker;
using Microsoft.Azure.Functions.Worker.Extensions.Redis;
using Microsoft.Extensions.Logging;

namespace AzureFunctionsRedis.Functions;

/// <summary>
/// Azure Function triggered by Redis Pub/Sub messages on the "orders" channel.
/// Simulates processing incoming order messages from Azure Managed Redis.
/// </summary>
public class OrderPubSubFunction
{
    private readonly ILogger<OrderPubSubFunction> _logger;

    public OrderPubSubFunction(ILogger<OrderPubSubFunction> logger)
    {
        _logger = logger;
    }

    /// <summary>
    /// Triggered when a message is published to the "orders" Pub/Sub channel.
    /// </summary>
    [Function("OrderPubSubTrigger")]
    public void Run(
        [RedisPubSubTrigger("RedisConnectionString", "orders")] string message)
    {
        _logger.LogInformation("========================================");
        _logger.LogInformation("[Pub/Sub] Order message received on 'orders' channel");
        _logger.LogInformation("[Pub/Sub] Raw message: {Message}", message);
        _logger.LogInformation("[Pub/Sub] Processed at: {Timestamp}", DateTime.UtcNow);
        _logger.LogInformation("========================================");
    }
}
