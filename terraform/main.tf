# ─────────────────────────────────────────────────────────────────
# Main Infrastructure - Azure Functions + Azure Managed Redis
# ─────────────────────────────────────────────────────────────────

# ─── Resource Group ───────────────────────────────────────────────

resource "azurerm_resource_group" "main" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

# ─── Azure Managed Redis (AMR) ────────────────────────────────────

resource "azurerm_managed_redis" "main" {
  name                = "${var.project_name}-amr"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku_name            = var.redis_sku_name
  tags                = var.tags

  default_database {
    client_protocol   = var.redis_client_protocol
    clustering_policy = var.redis_clustering_policy
    eviction_policy   = var.redis_eviction_policy
  }

  # NOTE: Keyspace notifications (notify-keyspace-events = "KEA") cannot be
  # configured declaratively via Terraform for Azure Managed Redis.
  # After deployment, run the following Redis CLI command:
  #   CONFIG SET notify-keyspace-events KEA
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
    # Redis connection string for Azure Managed Redis
    "RedisConnectionString"                 = "${azurerm_managed_redis.main.hostname}:${azurerm_managed_redis.main.default_database[0].port},password=${azurerm_managed_redis.main.default_database[0].primary_access_key},ssl=True,abortConnect=False"
    "FUNCTIONS_WORKER_RUNTIME"              = "dotnet-isolated"
    "APPINSIGHTS_INSTRUMENTATIONKEY"        = azurerm_application_insights.main.instrumentation_key
    "APPLICATIONINSIGHTS_CONNECTION_STRING" = azurerm_application_insights.main.connection_string
  }
}
