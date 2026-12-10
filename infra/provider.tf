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
   resource_providers_to_register = ["Microsoft.ServiceBus"]
}