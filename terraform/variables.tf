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

# ─── Azure Managed Redis (AMR) Configuration ─────────────────────

variable "redis_sku_name" {
  description = "Azure Managed Redis SKU. Options: Balanced_B0 through Balanced_B1000, MemoryOptimized_M10 through M1000, ComputeOptimized_X3 through X700, FlashOptimized_A250 through A4500"
  type        = string
  default     = "Balanced_B1"
}

variable "redis_client_protocol" {
  description = "Client protocol for the Redis database: Encrypted or Plaintext"
  type        = string
  default     = "Encrypted"

  validation {
    condition     = contains(["Encrypted", "Plaintext"], var.redis_client_protocol)
    error_message = "redis_client_protocol must be Encrypted or Plaintext."
  }
}

variable "redis_clustering_policy" {
  description = "Clustering policy: EnterpriseCluster or OSSCluster"
  type        = string
  default     = "OSSCluster"

  validation {
    condition     = contains(["EnterpriseCluster", "OSSCluster"], var.redis_clustering_policy)
    error_message = "redis_clustering_policy must be EnterpriseCluster or OSSCluster."
  }
}

variable "redis_eviction_policy" {
  description = "Eviction policy for the Redis database"
  type        = string
  default     = "volatile-lru"

  validation {
    condition = contains([
      "allkeys-lfu", "allkeys-lru", "allkeys-random",
      "volatile-lfu", "volatile-lru", "volatile-random", "volatile-ttl",
      "noeviction"
    ], var.redis_eviction_policy)
    error_message = "redis_eviction_policy must be a valid Redis eviction policy."
  }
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
