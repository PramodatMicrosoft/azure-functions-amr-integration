namespace AzureFunctionsRedis.Models;

/// <summary>
/// Represents an inventory alert event received via Redis.
/// </summary>
public class InventoryAlert
{
    public string AlertId { get; set; } = string.Empty;
    public string ProductId { get; set; } = string.Empty;
    public string ProductName { get; set; } = string.Empty;
    public int CurrentStock { get; set; }
    public int ReorderThreshold { get; set; }
    public string Severity { get; set; } = "Warning";
    public DateTime Timestamp { get; set; } = DateTime.UtcNow;
}
