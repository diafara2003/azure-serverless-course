// Storage Account
resource "azurerm_storage_account" "file_storage " {
  name                     = "orderstorage${var.environment}st001"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  
  tags = {
    course = "serverless"
  }
}

// Container
resource "azurerm_storage_container" "receipts" {
  name                  = "receiptscontainer"
  storage_account_id    = azurerm_storage_account.file_storage.name
  container_access_type = "private"
}