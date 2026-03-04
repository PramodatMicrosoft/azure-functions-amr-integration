# ─────────────────────────────────────────────────────────────────
# Variables
# ─────────────────────────────────────────────────────────────────

variable "subscription_id" {
  description = "Azure Subscription ID"
  type        = string
}

variable "resource_group_name" {
  description = "Name of the Azure Resource Group"
  type        = string
  default     = "rg-functions-amr-demo"
}

variable "location" {
  description = "Azure region for all resources"
  type        = string
  default     = "East US"
}

variable "project_name" {
  description = "Base name for all resources (lowercase, no special chars)"
  type        = string
  default     = "funcamrdemo"

  validation {
    condition     = can(regex("^[a-z0-9]{3,16}$", var.project_name))
    error_message = "project_name must be 3-16 lowercase alphanumeric characters."
  }
}

# ─── Redis Configuration ──────────────────────────────────────────

variable "redis_sku_name" {
  description = "Redis SKU: Basic, Standard, or Premium. Premium required for keyspace notifications."
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.redis_sku_name)
    error_message = "redis_sku_name must be Basic, Standard, or Premium."
  }
}

variable "redis_capacity" {
  description = "Redis cache capacity (family-dependent). C0-C6 for Basic/Standard, P1-P5 for Premium."
  type        = number
  default     = 1
}

variable "redis_family" {
  description = "Redis family: C (Basic/Standard) or P (Premium)"
  type        = string
  default     = "C"

  validation {
    condition     = contains(["C", "P"], var.redis_family)
    error_message = "redis_family must be C or P."
  }
}

variable "redis_enable_non_ssl_port" {
  description = "Enable the non-SSL port (6379). Recommended: false for production."
  type        = bool
  default     = false
}

variable "redis_minimum_tls_version" {
  description = "Minimum TLS version for Redis connections"
  type        = string
  default     = "1.2"
}

# ─── Function App Configuration ───────────────────────────────────

variable "function_app_sku" {
  description = "App Service Plan SKU for the Function App"
  type        = string
  default     = "Y1"
}

variable "function_dotnet_version" {
  description = ".NET version for the Function App"
  type        = string
  default     = "v8.0"
}

# ─── Tags ──────────────────────────────────────────────────────────

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default = {
    project     = "azure-functions-amr-integration"
    environment = "demo"
    managed_by  = "terraform"
  }
}
