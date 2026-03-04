using System.Text.Json;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Azure.Functions.Worker;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;
using StackExchange.Redis;
using AzureFunctionsRedis.Models;

namespace AzureFunctionsRedis.Functions;

/// <summary>
/// HTTP-triggered Azure Functions for publishing test messages to Redis
/// and checking Redis connectivity. Useful for manual testing and demos.
/// </summary>
public class HttpPublisherFunction
{
    private readonly ILogger<HttpPublisherFunction> _logger;
    private readonly IConfiguration _configuration;

    public HttpPublisherFunction(ILogger<HttpPublisherFunction> logger, IConfiguration configuration)
    {
        _logger = logger;
        _configuration = configuration;
    }

    /// <summary>
    /// Health check endpoint that verifies Redis connectivity.
    /// GET /api/health
    /// </summary>
    [Function("HealthCheck")]
    public async Task<IActionResult> HealthCheck(
        [HttpTrigger(AuthorizationLevel.Function, "get", Route = "health")] HttpRequest req)
    {
        try
        {
            var connectionString = _configuration["RedisConnectionString"];
            if (string.IsNullOrEmpty(connectionString))
            {
                return new OkObjectResult(new
                {
                    status = "Degraded",
                    message = "RedisConnectionString not configured",
                    timestamp = DateTime.UtcNow
                });
            }

            using var redis = await ConnectionMultiplexer.ConnectAsync(connectionString);
            var db = redis.GetDatabase();
            var pong = await db.PingAsync();

            return new OkObjectResult(new
            {
                status = "Healthy",
                redisPing = $"{pong.TotalMilliseconds}ms",
                timestamp = DateTime.UtcNow
            });
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Health check failed");
            return new OkObjectResult(new
            {
                status = "Unhealthy",
                error = ex.Message,
                timestamp = DateTime.UtcNow
            });
        }
    }

    /// <summary>
    /// Publishes a test order message to the "orders" Pub/Sub channel.
    /// POST /api/publish/order
    /// </summary>
    [Function("PublishOrder")]
    public async Task<IActionResult> PublishOrder(
        [HttpTrigger(AuthorizationLevel.Function, "post", Route = "publish/order")] HttpRequest req)
    {
        try
        {
            var connectionString = _configuration["RedisConnectionString"];
            if (string.IsNullOrEmpty(connectionString))
                return new BadRequestObjectResult("RedisConnectionString not configured");

            var order = new OrderMessage
            {
                OrderId = $"ORD-{Guid.NewGuid():N}"[..12],
                CustomerId = $"CUST-{Random.Shared.Next(1000, 9999)}",
                ProductName = GetRandomProduct(),
                Quantity = Random.Shared.Next(1, 10),
                UnitPrice = Math.Round((decimal)(Random.Shared.NextDouble() * 100 + 10), 2),
                Status = "New",
                CreatedAt = DateTime.UtcNow
            };

            var json = JsonSerializer.Serialize(order);

            using var redis = await ConnectionMultiplexer.ConnectAsync(connectionString);
            var subscriber = redis.GetSubscriber();
            await subscriber.PublishAsync(RedisChannel.Literal("orders"), json);

            _logger.LogInformation("Published order {OrderId} to 'orders' channel", order.OrderId);

            return new OkObjectResult(new { message = "Order published", order });
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Failed to publish order");
            return new StatusCodeResult(500);
        }
    }

    /// <summary>
    /// Pushes a test inventory alert to the "inventory-queue" Redis list.
    /// POST /api/publish/inventory-alert
    /// </summary>
    [Function("PublishInventoryAlert")]
    public async Task<IActionResult> PublishInventoryAlert(
        [HttpTrigger(AuthorizationLevel.Function, "post", Route = "publish/inventory-alert")] HttpRequest req)
    {
        try
        {
            var connectionString = _configuration["RedisConnectionString"];
            if (string.IsNullOrEmpty(connectionString))
                return new BadRequestObjectResult("RedisConnectionString not configured");

            var alert = new InventoryAlert
            {
                AlertId = $"ALT-{Guid.NewGuid():N}"[..12],
                ProductId = $"PROD-{Random.Shared.Next(100, 999)}",
                ProductName = GetRandomProduct(),
                CurrentStock = Random.Shared.Next(0, 15),
                ReorderThreshold = 20,
                Severity = Random.Shared.Next(0, 3) switch
                {
                    0 => "Critical",
                    1 => "Warning",
                    _ => "Info"
                },
                Timestamp = DateTime.UtcNow
            };

            var json = JsonSerializer.Serialize(alert);

            using var redis = await ConnectionMultiplexer.ConnectAsync(connectionString);
            var db = redis.GetDatabase();
            await db.ListLeftPushAsync("inventory-queue", json);

            _logger.LogInformation("Pushed inventory alert {AlertId} to 'inventory-queue'", alert.AlertId);

            return new OkObjectResult(new { message = "Inventory alert queued", alert });
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Failed to push inventory alert");
            return new StatusCodeResult(500);
        }
    }

    /// <summary>
    /// Adds a test notification event to the "notification-stream" Redis Stream.
    /// POST /api/publish/notification
    /// </summary>
    [Function("PublishNotification")]
    public async Task<IActionResult> PublishNotification(
        [HttpTrigger(AuthorizationLevel.Function, "post", Route = "publish/notification")] HttpRequest req)
    {
        try
        {
            var connectionString = _configuration["RedisConnectionString"];
            if (string.IsNullOrEmpty(connectionString))
                return new BadRequestObjectResult("RedisConnectionString not configured");

            var notification = new NotificationEvent
            {
                EventId = $"EVT-{Guid.NewGuid():N}"[..12],
                EventType = GetRandomEventType(),
                UserId = $"USR-{Random.Shared.Next(1000, 9999)}",
                Channel = GetRandomChannel(),
                Message = GetRandomNotificationMessage(),
                Priority = Random.Shared.Next(0, 3) switch
                {
                    0 => "High",
                    1 => "Normal",
                    _ => "Low"
                },
                Timestamp = DateTime.UtcNow
            };

            using var redis = await ConnectionMultiplexer.ConnectAsync(connectionString);
            var db = redis.GetDatabase();

            await db.StreamAddAsync("notification-stream", new NameValueEntry[]
            {
                new("eventId", notification.EventId),
                new("eventType", notification.EventType),
                new("userId", notification.UserId),
                new("channel", notification.Channel),
                new("message", notification.Message),
                new("priority", notification.Priority),
                new("timestamp", notification.Timestamp.ToString("o"))
            });

            _logger.LogInformation("Added notification {EventId} to 'notification-stream'", notification.EventId);

            return new OkObjectResult(new { message = "Notification added to stream", notification });
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Failed to add notification to stream");
            return new StatusCodeResult(500);
        }
    }

    private static string GetRandomProduct() =>
        (Random.Shared.Next(0, 8)) switch
        {
            0 => "Wireless Mouse",
            1 => "Mechanical Keyboard",
            2 => "USB-C Hub",
            3 => "Monitor Stand",
            4 => "Webcam HD",
            5 => "Noise-Cancelling Headphones",
            6 => "Laptop Sleeve",
            _ => "Desk Lamp"
        };

    private static string GetRandomEventType() =>
        (Random.Shared.Next(0, 5)) switch
        {
            0 => "OrderConfirmed",
            1 => "PaymentReceived",
            2 => "ShipmentDispatched",
            3 => "DeliveryCompleted",
            _ => "AccountUpdated"
        };

    private static string GetRandomChannel() =>
        (Random.Shared.Next(0, 4)) switch
        {
            0 => "email",
            1 => "sms",
            2 => "push",
            _ => "in-app"
        };

    private static string GetRandomNotificationMessage() =>
        (Random.Shared.Next(0, 5)) switch
        {
            0 => "Your order has been confirmed and is being processed.",
            1 => "Payment of $49.99 received successfully.",
            2 => "Your package has been shipped! Track it here.",
            3 => "Your order has been delivered.",
            _ => "Your account settings have been updated."
        };
}
