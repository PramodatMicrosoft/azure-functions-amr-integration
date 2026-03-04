namespace AzureFunctionsRedis.Models;

/// <summary>
/// Represents a notification event received via Redis Streams.
/// </summary>
public class NotificationEvent
{
    public string EventId { get; set; } = string.Empty;
    public string EventType { get; set; } = string.Empty;
    public string UserId { get; set; } = string.Empty;
    public string Channel { get; set; } = string.Empty;
    public string Message { get; set; } = string.Empty;
    public string Priority { get; set; } = "Normal";
    public DateTime Timestamp { get; set; } = DateTime.UtcNow;
}
