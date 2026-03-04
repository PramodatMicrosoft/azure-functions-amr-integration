using Microsoft.Azure.Functions.Worker;
using Microsoft.Azure.Functions.Worker.Extensions.Redis;
using Microsoft.Extensions.Logging;

namespace AzureFunctionsRedis.Functions;

/// <summary>
/// Azure Function triggered by Redis Pub/Sub keyspace notifications.
/// Monitors key events (SET, DEL, EXPIRE) on keys matching the "session:*" pattern.
/// Requires Redis keyspace notifications enabled (CONFIG SET notify-keyspace-events KEA).
/// </summary>
public class KeyspaceNotificationFunction
{
    private readonly ILogger<KeyspaceNotificationFunction> _logger;

    public KeyspaceNotificationFunction(ILogger<KeyspaceNotificationFunction> logger)
    {
        _logger = logger;
    }

    /// <summary>
    /// Triggered by keyspace notifications for keys matching "__keyevent@0__:set".
    /// Fires when any key is SET in database 0.
    /// </summary>
    [Function("KeyspaceSetNotification")]
    public void Run(
        [RedisPubSubTrigger("RedisConnectionString", "__keyevent@0__:set")] string key)
    {
        _logger.LogInformation("========================================");
        _logger.LogInformation("[Keyspace] Key SET event detected");
        _logger.LogInformation("[Keyspace] Key name: {Key}", key);
        _logger.LogInformation("[Keyspace] Detected at: {Timestamp}", DateTime.UtcNow);
        _logger.LogInformation("========================================");
    }
}
