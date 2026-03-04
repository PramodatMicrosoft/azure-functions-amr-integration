using System.Text.Json;
using StackExchange.Redis;

// ─────────────────────────────────────────────────────────────────
// Azure Managed Redis - Dummy Data Generator
// Publishes test data to Redis Pub/Sub, Lists, and Streams to
// trigger Azure Functions.
// ─────────────────────────────────────────────────────────────────

var connectionString = args.Length > 0 ? args[0] : "localhost:6379";
Console.WriteLine($"Connecting to Redis: {connectionString}");

ConnectionMultiplexer redis;
try
{
    redis = await ConnectionMultiplexer.ConnectAsync(connectionString);
    Console.WriteLine("Connected to Redis successfully!\n");
}
catch (Exception ex)
{
    Console.ForegroundColor = ConsoleColor.Red;
    Console.WriteLine($"Failed to connect to Redis: {ex.Message}");
    Console.ResetColor();
    Console.WriteLine("\nUsage: dotnet run [redis-connection-string]");
    Console.WriteLine("  Default: localhost:6379");
    Console.WriteLine("  AMR:     your-amr-instance.redis.cache.windows.net:10000,password=xxx,ssl=True,abortConnect=False");
    return;
}

var db = redis.GetDatabase();
var subscriber = redis.GetSubscriber();
var random = new Random();

// Products for dummy data
string[] products = [
    "Wireless Mouse", "Mechanical Keyboard", "USB-C Hub", "Monitor Stand",
    "Webcam HD", "Noise-Cancelling Headphones", "Laptop Sleeve", "Desk Lamp"
];

string[] eventTypes = [
    "OrderConfirmed", "PaymentReceived", "ShipmentDispatched",
    "DeliveryCompleted", "AccountUpdated"
];

string[] channels = ["email", "sms", "push", "in-app"];
string[] severities = ["Critical", "Warning", "Info"];
string[] priorities = ["High", "Normal", "Low"];

string[] messages = [
    "Your order has been confirmed and is being processed.",
    "Payment of $49.99 received successfully.",
    "Your package has been shipped! Track it here.",
    "Your order has been delivered.",
    "Your account settings have been updated."
];

Console.WriteLine("=== Azure Managed Redis Data Generator ===\n");
Console.WriteLine("This tool generates dummy data for 3 patterns:");
Console.WriteLine("  1. Pub/Sub   -> 'orders' channel (triggers OrderPubSubTrigger)");
Console.WriteLine("  2. List/Queue -> 'inventory-queue' list (triggers InventoryListTrigger)");
Console.WriteLine("  3. Stream    -> 'notification-stream' (triggers NotificationStreamTrigger)\n");

bool running = true;
while (running)
{
    Console.WriteLine("Select an option:");
    Console.WriteLine("  [1] Send order via Pub/Sub");
    Console.WriteLine("  [2] Push inventory alert to Queue (List)");
    Console.WriteLine("  [3] Add notification to Stream");
    Console.WriteLine("  [4] Send BATCH (5 of each type)");
    Console.WriteLine("  [5] Continuous mode (1 msg/sec for 30 seconds)");
    Console.WriteLine("  [6] Set a key (triggers keyspace notification)");
    Console.WriteLine("  [Q] Quit\n");
    Console.Write("Choice: ");
    var input = Console.ReadLine()?.Trim().ToUpperInvariant();

    switch (input)
    {
        case "1":
            await PublishOrder();
            break;
        case "2":
            await PushInventoryAlert();
            break;
        case "3":
            await AddNotificationToStream();
            break;
        case "4":
            await SendBatch();
            break;
        case "5":
            await ContinuousMode();
            break;
        case "6":
            await SetKey();
            break;
        case "Q":
            running = false;
            break;
        default:
            Console.WriteLine("Invalid choice, try again.\n");
            break;
    }
}

redis.Dispose();
Console.WriteLine("Goodbye!");

// ─── Helper Methods ──────────────────────────────────────────────

async Task PublishOrder()
{
    var order = new
    {
        OrderId = $"ORD-{Guid.NewGuid():N}"[..12],
        CustomerId = $"CUST-{random.Next(1000, 9999)}",
        ProductName = products[random.Next(products.Length)],
        Quantity = random.Next(1, 10),
        UnitPrice = Math.Round((decimal)(random.NextDouble() * 100 + 10), 2),
        Status = "New",
        CreatedAt = DateTime.UtcNow
    };

    var json = JsonSerializer.Serialize(order);
    await subscriber.PublishAsync(RedisChannel.Literal("orders"), json);

    Console.ForegroundColor = ConsoleColor.Green;
    Console.WriteLine($"  >> Published order {order.OrderId} -> Pub/Sub 'orders'");
    Console.ResetColor();
    Console.WriteLine($"    {json}\n");
}

async Task PushInventoryAlert()
{
    var alert = new
    {
        AlertId = $"ALT-{Guid.NewGuid():N}"[..12],
        ProductId = $"PROD-{random.Next(100, 999)}",
        ProductName = products[random.Next(products.Length)],
        CurrentStock = random.Next(0, 15),
        ReorderThreshold = 20,
        Severity = severities[random.Next(severities.Length)],
        Timestamp = DateTime.UtcNow
    };

    var json = JsonSerializer.Serialize(alert);
    await db.ListLeftPushAsync("inventory-queue", json);

    Console.ForegroundColor = ConsoleColor.Yellow;
    Console.WriteLine($"  >> Pushed alert {alert.AlertId} -> List 'inventory-queue'");
    Console.ResetColor();
    Console.WriteLine($"    {json}\n");
}

async Task AddNotificationToStream()
{
    var eventId = $"EVT-{Guid.NewGuid():N}"[..12];
    var eventType = eventTypes[random.Next(eventTypes.Length)];
    var userId = $"USR-{random.Next(1000, 9999)}";
    var channel = channels[random.Next(channels.Length)];
    var message = messages[random.Next(messages.Length)];
    var priority = priorities[random.Next(priorities.Length)];
    var timestamp = DateTime.UtcNow.ToString("o");

    var streamId = await db.StreamAddAsync("notification-stream",
    [
        new NameValueEntry("eventId", eventId),
        new NameValueEntry("eventType", eventType),
        new NameValueEntry("userId", userId),
        new NameValueEntry("channel", channel),
        new NameValueEntry("message", message),
        new NameValueEntry("priority", priority),
        new NameValueEntry("timestamp", timestamp)
    ]);

    Console.ForegroundColor = ConsoleColor.Cyan;
    Console.WriteLine($"  >> Added {eventId} -> Stream 'notification-stream' (ID: {streamId})");
    Console.ResetColor();
    Console.WriteLine($"    Type={eventType}, User={userId}, Channel={channel}, Priority={priority}\n");
}

async Task SetKey()
{
    var key = $"session:{Guid.NewGuid():N}"[..20];
    var value = JsonSerializer.Serialize(new
    {
        UserId = $"USR-{random.Next(1000, 9999)}",
        LoginTime = DateTime.UtcNow,
        IpAddress = $"192.168.{random.Next(1, 255)}.{random.Next(1, 255)}"
    });

    await db.StringSetAsync(key, value, TimeSpan.FromMinutes(5));

    Console.ForegroundColor = ConsoleColor.Magenta;
    Console.WriteLine($"  >> SET key '{key}' (triggers keyspace notification)");
    Console.ResetColor();
    Console.WriteLine($"    {value}\n");
}

async Task SendBatch()
{
    Console.WriteLine("\n  Sending batch: 5 orders + 5 alerts + 5 notifications...\n");

    for (int i = 0; i < 5; i++)
    {
        await PublishOrder();
        await PushInventoryAlert();
        await AddNotificationToStream();
        await Task.Delay(200);
    }

    Console.WriteLine("  Batch complete!\n");
}

async Task ContinuousMode()
{
    Console.WriteLine("\n  Continuous mode: sending 1 message/sec for 30 seconds...");
    Console.WriteLine("  Press Ctrl+C to stop early.\n");

    for (int i = 0; i < 30; i++)
    {
        var type = random.Next(0, 3);
        switch (type)
        {
            case 0:
                await PublishOrder();
                break;
            case 1:
                await PushInventoryAlert();
                break;
            case 2:
                await AddNotificationToStream();
                break;
        }
        await Task.Delay(1000);
    }

    Console.WriteLine("  Continuous mode complete!\n");
}
