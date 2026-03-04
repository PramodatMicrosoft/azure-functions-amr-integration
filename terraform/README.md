# Terraform for Azure Functions + Azure Managed Redis (AMR) Integration

## Infrastructure Provisioned

| Resource | Terraform Resource | Purpose |
|---|---|---|
| Resource Group | `azurerm_resource_group` | Container for all resources |
| Azure Managed Redis | `azurerm_managed_redis` | AMR instance with embedded default database |
| Storage Account | `azurerm_storage_account` | Required by Azure Functions runtime |
| Log Analytics Workspace | `azurerm_log_analytics_workspace` | Backend for Application Insights |
| Application Insights | `azurerm_application_insights` | Monitoring and telemetry |
| App Service Plan | `azurerm_service_plan` | Hosting plan (Consumption by default) |
| Function App | `azurerm_windows_function_app` | Azure Functions with Redis triggers |

## Quick Start

```bash
cd terraform

# Copy and edit variables
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your subscription_id

# Initialize, plan, and apply
terraform init
terraform plan
terraform apply
```

## Deploying Function Code

After `terraform apply`, deploy the function code:

```bash
# From the project root
dotnet publish AzureFunctionsRedis.csproj -c Release -o ./publish
cd publish
func azure functionapp publish $(terraform -chdir=../terraform output -raw function_app_name)
```

## Limitations & Notes

See the **Terraform Limitations** section in the root [README.md](../README.md#terraform-limitations) for details on what cannot be fully automated via Terraform.
