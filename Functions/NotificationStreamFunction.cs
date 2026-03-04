using Microsoft.Azure.Functions.Worker;
using Microsoft.Azure.Functions.Worker.Extensions.Redis;
using Microsoft.Extensions.Logging;

namespace AzureFunctionsRedis.Functions;

/// <summary>
/// Azure Function triggered by Redis Stream entries on the "notification-stream" stream.
/// Simulates processing event-driven notifications using Redis Streams.
/// </summary>
public class NotificationStreamFunction
{
    private readonly ILogger<NotificationStreamFunction> _logger;

    public NotificationStreamFunction(ILogger<NotificationStreamFunction> logger)
    {
        _logger = logger;
    }

    /// <summary>
    /// Triggered when new entries are added to the "notification-stream" Redis Stream.
    /// Redis Streams provide durable, ordered event processing with consumer group support.
    /// </summary>
    [Function("NotificationStreamTrigger")]
    public void Run(
        [RedisStreamTrigger("RedisConnectionString", "notification-stream")] string message)
    {
        _logger.LogInformation("========================================");
        _logger.LogInformation("[Stream] Notification event received from 'notification-stream'");
        _logger.LogInformation("[Stream] Raw message: {Message}", message);
        _logger.LogInformation("[Stream] Processed at: {Timestamp}", DateTime.UtcNow);
        _logger.LogInformation("========================================");
    }
}
