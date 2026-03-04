# ─────────────────────────────────────────────────────────────────
# Main Infrastructure - Azure Functions + Azure Managed Redis
# ─────────────────────────────────────────────────────────────────

# ─── Resource Group ───────────────────────────────────────────────

resource "azurerm_resource_group" "main" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

# ─── Azure Managed Redis (Azure Cache for Redis) ─────────────────

resource "azurerm_redis_cache" "main" {
  name                 = "${var.project_name}-redis"
  location             = azurerm_resource_group.main.location
  resource_group_name  = azurerm_resource_group.main.name
  capacity             = var.redis_capacity
  family               = var.redis_family
  sku_name             = var.redis_sku_name
  non_ssl_port_enabled = var.redis_enable_non_ssl_port
  minimum_tls_version  = var.redis_minimum_tls_version
  tags                 = var.tags

  redis_configuration {
    # Enable keyspace notifications for the KeyspaceSetNotification trigger.
    # "KEA" = Keyspace events + Evicted events + All commands
    notify_keyspace_events = "KEA"
    maxmemory_policy       = "volatile-lru"
  }
}

# ─── Storage Account (required by Azure Functions) ────────────────

resource "azurerm_storage_account" "functions" {
  name                     = "${var.project_name}funcsa"
  location                 = azurerm_resource_group.main.location
  resource_group_name      = azurerm_resource_group.main.name
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = var.tags
}

# ─── Log Analytics Workspace (for Application Insights) ──────────

resource "azurerm_log_analytics_workspace" "main" {
  name                = "${var.project_name}-law"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = var.tags
}

# ─── Application Insights ────────────────────────────────────────

resource "azurerm_application_insights" "main" {
  name                = "${var.project_name}-appinsights"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "web"
  tags                = var.tags
}

# ─── App Service Plan (Function App hosting) ─────────────────────

resource "azurerm_service_plan" "main" {
  name                = "${var.project_name}-asp"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Windows"
  sku_name            = var.function_app_sku
  tags                = var.tags
}

# ─── Azure Function App ──────────────────────────────────────────

resource "azurerm_windows_function_app" "main" {
  name                       = "${var.project_name}-func"
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  service_plan_id            = azurerm_service_plan.main.id
  storage_account_name       = azurerm_storage_account.functions.name
  storage_account_access_key = azurerm_storage_account.functions.primary_access_key
  tags                       = var.tags

  site_config {
    application_stack {
      dotnet_version              = var.function_dotnet_version
      use_dotnet_isolated_runtime = true
    }
  }

  app_settings = {
    # Redis connection string — uses SSL port 6380 by default
    "RedisConnectionString"                 = "${azurerm_redis_cache.main.hostname}:${azurerm_redis_cache.main.ssl_port},password=${azurerm_redis_cache.main.primary_access_key},ssl=True,abortConnect=False"
    "FUNCTIONS_WORKER_RUNTIME"              = "dotnet-isolated"
    "APPINSIGHTS_INSTRUMENTATIONKEY"        = azurerm_application_insights.main.instrumentation_key
    "APPLICATIONINSIGHTS_CONNECTION_STRING" = azurerm_application_insights.main.connection_string
  }
}
