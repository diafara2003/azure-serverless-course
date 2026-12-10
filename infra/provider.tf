terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "=5.0"
    }
  }
}

provider "azurerm" {
  features {}

  # Namespaces que la suscripción debe tener registrados para crear estos recursos.
  # El provider registra los que falten en cada plan/apply (nunca des-registra).
  # Al agregar un tipo de recurso de un servicio nuevo, agrega aquí su namespace.
  resource_providers_to_register = [
    "Microsoft.Web",                 # App Service Plan, Function Apps
    "Microsoft.Storage",             # Storage accounts
    "Microsoft.OperationalInsights", # Log Analytics Workspace
    "Microsoft.Insights",            # Application Insights, diagnostic settings
    "Microsoft.ServiceBus",          # Service Bus namespace, colas
  ]
}
