resource "azurerm_servicebus_namespace" "name" {
  name = "${var.project_name}-${var.environment}-sb001"
  location = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku = "Standard"
  tags = {
    "course" = "serverless"
  }
}

resource "azurerm_servicebus_queue" "queue" {
  name = "${var.project_name}-${var.environment}-queue01"
  namespace_id = azurerm_servicebus_namespace.name.id
  max_delivery_count = 10
}

resource "azurerm_servicesbuss_namespace_authorization_rule" "auth_rule" {
  name = "${var.project_name}-${var.environment}-auth01"
  namespace_id = azurerm_servicebus_namespace.name.id
  resource_group_name = azurerm_resource_group.main.name
  send = true
}