# Consumidor de órdenes (.NET 10 isolated): lee la cola de Service Bus y guarda
# los comprobantes en el contenedor "receipts" de la storage file_storage.

# Un plan Flex (FC1) admite una sola Function App: el consumidor necesita el suyo.
# No tiene cargo fijo; se paga por ejecución y memoria.
resource "azurerm_service_plan" "order_process_plan" {
  name                = "${var.project_name}-process-${var.environment}-asp"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = "FC1"
}

# Contenedor propio para el paquete desplegado: si compartiera el de la API,
# cada deploy pisaría el código de la otra app.
resource "azurerm_storage_container" "order_process_deploy" {
  name                  = "order-process-deploy"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

resource "azurerm_function_app_flex_consumption" "order-process" {
  # El nombre es global en Azure (<nombre>.azurewebsites.net): "order-process-dev-func" ya estaba tomado.
  name                = "${var.project_name}-process-${var.environment}-func01"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  service_plan_id     = azurerm_service_plan.order_process_plan.id

  storage_container_type      = "blobContainer"
  storage_container_endpoint  = "${azurerm_storage_account.main.primary_blob_endpoint}${azurerm_storage_container.order_process_deploy.name}"
  storage_authentication_type = "StorageAccountConnectionString"
  storage_access_key          = azurerm_storage_account.main.primary_access_key

  # En Flex el runtime va aquí, no en FUNCTIONS_WORKER_RUNTIME.
  runtime_name           = "dotnet-isolated"
  runtime_version        = "10.0"
  maximum_instance_count = 40
  instance_memory_in_mb  = 2048

  # Para desplegar con publish profile, igual que la API.
  webdeploy_publish_basic_authentication_enabled = true

  site_config {
    application_insights_connection_string = azurerm_application_insights.order_insights.connection_string
  }

  # Solo settings propios de la app. Runtime, storage y App Insights ya están arriba.
  app_settings = {
    "ServiceBusConnectionString"      = azurerm_servicebus_namespace_authorization_rule.listen_rule.primary_connection_string
    "QUEUE_NAME"                      = azurerm_servicebus_queue.queue.name
    "ReceiptsStorageConnectionString" = azurerm_storage_account.file_storage.primary_connection_string
    "BlobContainerName"               = azurerm_storage_container.receipts.name
  }

  tags = {
    "src"    = "terraform"
    "course" = "serverless"
  }
}

resource "azurerm_application_insights" "order_insights" {
  name                = "order-insights-${var.environment}ai001"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  application_type    = "web"

  workspace_id = azurerm_log_analytics_workspace.main.id
}

# Regla SAS solo de lectura para el consumidor (la de la API solo envía).
resource "azurerm_servicebus_namespace_authorization_rule" "listen_rule" {
  name         = "listen-rule"
  namespace_id = azurerm_servicebus_namespace.name.id
  listen       = true
}
