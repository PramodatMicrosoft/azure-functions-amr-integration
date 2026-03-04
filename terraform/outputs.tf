# ─────────────────────────────────────────────────────────────────
# Outputs
# ─────────────────────────────────────────────────────────────────

# ─── Resource Group ────────────────────────────────────────────────

output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

# ─── Azure Function App ───────────────────────────────────────────

output "function_app_name" {
  description = "Name of the Azure Function App"
  value       = azurerm_windows_function_app.main.name
}

output "function_app_url" {
  description = "Default hostname of the Function App"
  value       = "https://${azurerm_windows_function_app.main.default_hostname}"
}

output "function_app_health_endpoint" {
  description = "Health check endpoint URL"
  value       = "https://${azurerm_windows_function_app.main.default_hostname}/api/health"
}

# ─── Azure Managed Redis ──────────────────────────────────────────

output "redis_hostname" {
  description = "Azure Managed Redis hostname"
  value       = azurerm_managed_redis.main.hostname
}

output "redis_port" {
  description = "Azure Managed Redis database port"
  value       = azurerm_managed_redis.main.default_database[0].port
}

output "redis_connection_string" {
  description = "Azure Managed Redis connection string (sensitive)"
  value       = "${azurerm_managed_redis.main.hostname}:${azurerm_managed_redis.main.default_database[0].port},password=${azurerm_managed_redis.main.default_database[0].primary_access_key},ssl=True,abortConnect=False"
  sensitive   = true
}

# ─── Application Insights ─────────────────────────────────────────

output "appinsights_instrumentation_key" {
  description = "Application Insights instrumentation key"
  value       = azurerm_application_insights.main.instrumentation_key
  sensitive   = true
}

output "appinsights_connection_string" {
  description = "Application Insights connection string"
  value       = azurerm_application_insights.main.connection_string
  sensitive   = true
}

# ─── Storage Account ──────────────────────────────────────────────

output "storage_account_name" {
  description = "Storage account name used by Function App"
  value       = azurerm_storage_account.functions.name
}
