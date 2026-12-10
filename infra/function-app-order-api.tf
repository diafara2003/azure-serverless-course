resource "azurerm_log_analytics_workspace" "main" {
  name                = "${var.project_name}-${var.environment}-law"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30

  tags = {
    "course" = "serverless"
  }
}


resource "azurerm_application_insights" "app1_insights" {
  name                = "${var.environment}-${var.project_name}-app1-ai"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  application_type    = "other"
  workspace_id        = azurerm_log_analytics_workspace.main.id
  tags = {
    "course" = "serverless"
    "func"   = "${var.project_name}-api-${var.environment}"
  }

}


# Flex Consumption guarda el paquete de código desplegado en un contenedor de blobs.
resource "azurerm_storage_container" "order_api_deploy" {
  name                  = "order-api-deploy"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

resource "azurerm_function_app_flex_consumption" "order-api-func" {
  name                = "${var.project_name}-api-${var.environment}-func01"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  service_plan_id     = azurerm_service_plan.my_plan.id

  # Dónde vive el código desplegado y cómo se autentica la app contra ese storage
  storage_container_type      = "blobContainer"
  storage_container_endpoint  = "${azurerm_storage_account.main.primary_blob_endpoint}${azurerm_storage_container.order_api_deploy.name}"
  storage_authentication_type = "StorageAccountConnectionString"
  storage_access_key          = azurerm_storage_account.main.primary_access_key

  # En Flex el runtime va aquí, no en FUNCTIONS_WORKER_RUNTIME
  runtime_name           = "python"
  runtime_version        = "3.11"
  maximum_instance_count = 40
  instance_memory_in_mb  = 2048

  # Necesario para desplegar con publish profile (usuario/password del SCM).
  # En Flex viene desactivado por defecto.
  webdeploy_publish_basic_authentication_enabled = true

  site_config {
    application_insights_connection_string = azurerm_application_insights.app1_insights.connection_string
  }
  app_settings = {
    "FUNCTIONS_EXTENSION_VERSION"                = "3.11"
    "FUNCTIONS_WORKER_RUNTIME"                   = "python"
    "azureWebJobsStorage"                        = azurerm_storage_account.main.primary_connection_string
    "APPINSIGHTS_INSTRUMENTATIONKEY"             = azurerm_application_insights.app1_insights.instrumentation_key
    "APPINSIGHTS_CONNECTION_STRING"              = azurerm_application_insights.app1_insights.connection_string
    "ApplicationInsightsAgent_EXTENSION_VERSION" = "~3"
  }

  tags = {
    "course" = "serverless"
    "func"   = "${var.project_name}-api-${var.environment}"
  }
}

data "azurerm_monitor_diagnostic_categories" "func" {
  resource_id = azurerm_function_app_flex_consumption.order-api-func.id
}

locals {
  desired_logs = toset([
    "FunctionAppLogs",
    "AppServiceConsoleLogs",
    "AppServiceAppLogs",
    "AppServiceHTTPLogs",
    "AppServicePlatformLogs"
  ])

  available_logs = toset(data.azurerm_monitor_diagnostic_categories.func.log_category_types)
  enabled_logs   = setintersection(local.desired_logs, local.available_logs)

  desired_metrics = toset([
    "AllMetrics"
  ])

  valid_metrics   = toset(data.azurerm_monitor_diagnostic_categories.func.metrics)
  enabled_metrics = setintersection(local.desired_metrics, local.valid_metrics)
}

resource "azurerm_monitor_diagnostic_setting" "func_to_law" {
  name                       = "${var.project_name}-${var.environment}-func-diagnostics"
  target_resource_id         = azurerm_function_app_flex_consumption.order-api-func.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  dynamic "enabled_log" {
    for_each = local.enabled_logs
    content {
      category = enabled_log.value
    }
  }

  dynamic "enabled_metric" {
    for_each = local.enabled_metrics
    content {
      category = enabled_metric.value
    }
  }
}