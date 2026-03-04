# Azure Functions + Azure Managed Redis (AMR) Integration Demo

This project demonstrates **Azure Functions triggered by Azure Managed Redis** for incoming messages and event processing. It showcases three Redis-based messaging patterns integrated with Azure Functions:

| Pattern | Redis Feature | Function | Use Case |
|---------|---------------|----------|----------|
| **Pub/Sub** | Channel messaging | `OrderPubSubTrigger` | Real-time order processing |
| **Queue (List)** | LPUSH/RPOP | `InventoryListTrigger` | FIFO inventory alert queue |
| **Stream** | XADD/XREAD | `NotificationStreamTrigger` | Durable event notification processing |
| **Keyspace** | Key events | `KeyspaceSetNotification` | React to key SET operations |

## Architecture

```
┌──────────────────────┐         ┌──────────────────────┐         ┌──────────────────┐
│   Data Generator     │         │  Azure Managed Redis │         │  Azure Functions  │
│   (Console App)      │────────>│       (AMR)          │────────>│                  │
│                      │         │                      │         │  - Pub/Sub Trigger │
│  - Orders (Pub/Sub)  │         │  - orders channel    │         │  - List Trigger    │
│  - Alerts (List)     │         │  - inventory-queue   │         │  - Stream Trigger  │
│  - Notifications     │         │  - notification-     │         │  - Keyspace Trigger│
│    (Stream)          │         │    stream            │         │                    │
└──────────────────────┘         └──────────────────────┘         └──────────────────┘
                                                                           │
                                 ┌──────────────────────┐                  │
                                 │  HTTP Endpoints      │<─────────────────┘
                                 │  /api/health         │
                                 │  /api/publish/order   │
                                 │  /api/publish/        │
                                 │    inventory-alert    │
                                 │  /api/publish/        │
                                 │    notification       │
                                 └──────────────────────┘
```

## Project Structure

```
├── AzureFunctionsRedis.csproj    # Azure Functions project
├── Program.cs                     # Functions host setup
├── host.json                      # Functions host configuration
├── local.settings.json            # Local settings (connection strings)
├── Functions/
│   ├── OrderPubSubFunction.cs     # Pub/Sub trigger for orders
│   ├── InventoryListFunction.cs   # List trigger for inventory alerts
│   ├── NotificationStreamFunction.cs  # Stream trigger for notifications
│   ├── KeyspaceNotificationFunction.cs # Keyspace event trigger
│   └── HttpPublisherFunction.cs   # HTTP endpoints for testing
├── Models/
│   ├── OrderMessage.cs            # Order data model
│   ├── InventoryAlert.cs          # Inventory alert model
│   └── NotificationEvent.cs       # Notification event model
├── DataGenerator/                 # Console app for generating test data
│   ├── DataGenerator.csproj
│   └── Program.cs
└── tests/
    ├── Test-AzureFunctionsRedis.ps1  # Integration test script
    └── Test-RedisConnectivity.ps1    # Redis connectivity test script
```

## Prerequisites

- [.NET 8 SDK](https://dotnet.microsoft.com/download/dotnet/8.0)
- [Azure Functions Core Tools v4](https://learn.microsoft.com/en-us/azure/azure-functions/functions-run-local)
- Redis instance (one of the following):
  - [Azure Managed Redis](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/managed-redis/managed-redis-overview) (recommended for production)
  - Local Redis via Docker: `docker run -d -p 6379:6379 redis`
  - [Redis for Windows](https://github.com/microsoftarchive/redis/releases)

## Getting Started

### 1. Clone the Repository

```bash
git clone https://github.com/YOUR_USERNAME/azure-functions-amr-integration.git
cd azure-functions-amr-integration
```

### 2. Start Redis (Local Development)

```bash
# Using Docker
docker run -d --name redis-local -p 6379:6379 redis

# Verify
docker exec redis-local redis-cli PING
```

### 3. Configure Connection String

Edit `local.settings.json`:

```json
{
  "Values": {
    "RedisConnectionString": "localhost:6379"
  }
}
```

For **Azure Managed Redis**, use:
```json
{
  "Values": {
    "RedisConnectionString": "your-amr-instance.redis.cache.windows.net:10000,password=YOUR_ACCESS_KEY,ssl=True,abortConnect=False"
  }
}
```

### 4. Enable Keyspace Notifications (for KeyspaceSetNotification trigger)

```bash
redis-cli CONFIG SET notify-keyspace-events KEA
```

### 5. Run Azure Functions

```bash
dotnet build AzureFunctionsRedis.csproj
func start
```

### 6. Generate Test Data

In a separate terminal:

```bash
cd DataGenerator
dotnet run
# Or with a custom connection string:
dotnet run -- "localhost:6379"
```

The data generator provides an interactive menu:
- **[1]** Send an order via Pub/Sub
- **[2]** Push an inventory alert to the queue
- **[3]** Add a notification to the stream
- **[4]** Send a batch (5 of each)
- **[5]** Continuous mode (30 seconds)
- **[6]** Set a key (triggers keyspace notification)

### 7. Test via HTTP Endpoints

```bash
# Health check
curl http://localhost:7071/api/health

# Publish an order (Pub/Sub)
curl -X POST http://localhost:7071/api/publish/order

# Push an inventory alert (List/Queue)
curl -X POST http://localhost:7071/api/publish/inventory-alert

# Add a notification (Stream)
curl -X POST http://localhost:7071/api/publish/notification
```

## Running Tests

### Integration Tests (requires Functions running + Redis)

```powershell
# Start functions first: func start
.\tests\Test-AzureFunctionsRedis.ps1

# With custom URLs
.\tests\Test-AzureFunctionsRedis.ps1 -FunctionsBaseUrl "http://localhost:7071" -RedisConnection "localhost:6379"
```

### Redis Connectivity Tests

```powershell
.\tests\Test-RedisConnectivity.ps1

# For Azure Managed Redis
.\tests\Test-RedisConnectivity.ps1 -RedisHost "your-amr.redis.cache.windows.net" -RedisPort 10000 -RedisPassword "your-key" -UseSsl
```

## Azure Managed Redis Configuration

When deploying to Azure, configure these application settings:

| Setting | Value |
|---------|-------|
| `RedisConnectionString` | Your AMR connection string |
| `FUNCTIONS_WORKER_RUNTIME` | `dotnet-isolated` |

### AMR Connection String Format

```
your-instance.redis.cache.windows.net:10000,password=YOUR_ACCESS_KEY,ssl=True,abortConnect=False
```

## How It Works

### 1. Pub/Sub Trigger (OrderPubSubFunction)
- Listens on the `orders` Redis channel
- Triggered instantly when a message is published via `PUBLISH orders <json>`
- Best for: real-time, fire-and-forget messaging

### 2. List Trigger (InventoryListFunction)
- Polls the `inventory-queue` Redis list
- Triggered when items are pushed via `LPUSH inventory-queue <json>`
- Best for: reliable FIFO queue processing

### 3. Stream Trigger (NotificationStreamFunction)
- Reads from the `notification-stream` Redis Stream
- Triggered when entries are added via `XADD notification-stream * field value`
- Best for: durable, ordered event processing with replay capability

### 4. Keyspace Notification (KeyspaceNotificationFunction)
- Subscribes to `__keyevent@0__:set` channel
- Triggered when any key is SET in Redis database 0
- Best for: cache invalidation, session tracking, audit logging

## Terraform Deployment

All Azure infrastructure is defined as Terraform code in the `terraform/` directory.

### Quick Start

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars — set your subscription_id

terraform init
terraform plan
terraform apply
```

### Deploy Function Code After Provisioning

```bash
# Build and publish
dotnet publish AzureFunctionsRedis.csproj -c Release -o ./publish

# Deploy to Azure (reads function app name from Terraform output)
cd publish
func azure functionapp publish $(terraform -chdir=../terraform output -raw function_app_name)
```

### Terraform Limitations

The following aspects **cannot** be fully automated with Terraform alone:

| Limitation | Details | Workaround |
|---|---|---|
| **Function code deployment** | Terraform provisions infrastructure only; it does not build or deploy .NET application code | Use `func azure functionapp publish` or CI/CD (GitHub Actions) after `terraform apply` |
| **Azure Managed Redis (new SKU)** | The new "Azure Managed Redis" product (Enterprise/Flash tiers via `Microsoft.Cache/redisEnterprise`) uses `azurerm_redis_enterprise_cluster`. The standard `azurerm_redis_cache` resource provisions "Azure Cache for Redis" (Basic/Standard/Premium) which also supports Redis triggers | Switch to `azurerm_redis_enterprise_cluster` + `azurerm_redis_enterprise_database` for Enterprise tier |
| **Redis keyspace notification config at runtime** | Terraform sets `notify-keyspace-events` via `redis_configuration`, but only works on Premium tier for custom CONFIG commands | Use Premium SKU or run `CONFIG SET` manually via redis-cli |
| **Function App warm-up / slot configuration** | Complex deployment slot swapping and warm-up rules need manual or CI/CD automation | Use GitHub Actions deployment workflow |
| **Redis firewall rules for Function App** | Dynamic outbound IPs of consumption plan Functions make static firewall rules impractical | Use Premium plan with VNet integration + Private Endpoints, or use `azurerm_redis_firewall_rule` with known IPs |

## License

MIT
