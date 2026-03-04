using Microsoft.Azure.Functions.Worker;
using Microsoft.Azure.Functions.Worker.Extensions.Redis;
using Microsoft.Extensions.Logging;

namespace AzureFunctionsRedis.Functions;

/// <summary>
/// Azure Function triggered by Redis List operations on the "inventory-queue" list.
/// Simulates a queue-based consumer for inventory alerts using Redis Lists (LPUSH/RPUSH).
/// </summary>
public class InventoryListFunction
{
    private readonly ILogger<InventoryListFunction> _logger;

    public InventoryListFunction(ILogger<InventoryListFunction> logger)
    {
        _logger = logger;
    }

    /// <summary>
    /// Triggered when items are pushed to the "inventory-queue" Redis list.
    /// Processes items from the list as a queue (FIFO pattern).
    /// </summary>
    [Function("InventoryListTrigger")]
    public void Run(
        [RedisListTrigger("RedisConnectionString", "inventory-queue")] string message)
    {
        _logger.LogInformation("========================================");
        _logger.LogInformation("[List/Queue] Inventory alert dequeued from 'inventory-queue'");
        _logger.LogInformation("[List/Queue] Raw message: {Message}", message);
        _logger.LogInformation("[List/Queue] Processed at: {Timestamp}", DateTime.UtcNow);
        _logger.LogInformation("========================================");
    }
}
