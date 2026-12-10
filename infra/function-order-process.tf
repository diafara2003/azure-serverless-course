resource "azurerm_linux_function_app" "order-process" {
    name ="order-process-${var.environment}-func"
    resource_group_name = azurerm_resource_group.main.name
    location = azurerm_resource_group.main.location
    service_plan_id = azurerm_service_plan.my_plan.id

    storage_account_name = azurerm_storage_account.main.name
    storage_account_access_key = azurerm_storage_account.main.primary_access_key

    site_config {
        application_stack {
           dotnet_version = "9.0"
           use_dotnet_isolated_runtime = true
        }
    }


app_settings = {
    FUNTIONS_WORKER_RUNTIME = "dotnet-isolated"
    AzureWebJobsStorage = azurerm_storage_account.main.primary_connection_string
    BlolbContainerName = azurerm_storage_container.receipts.name
    website_run_from_package = "1"
    APPINSIGHTS_INSTRUMENTATIONKEY = azurerm_application_insights.order_insights.instrumentation_key
    APPINSIGHTS_CONNECTION_STRING = azurerm_application_insights.order_insights.connection_string
    ApplicationInsightsAgent_EXTENSION_VERSION = "~3"
    ServiceBusConnectionString = azurerm_servicebus_namespace_authorization_rule.listen_rule.primary_connection_string
    
}

tags = {
    "src" = "terraform"
    "course"   = "serverless"
}
}

resource "azurerm_application_insights" "order_insights" {
  name                = "order-insights-${var.environment}ai001"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  application_type    = "web"

  workspace_id = azurerm_log_analytics_workspace.main.id
}


resource "azurerm_servicebus_namespace_authorization_rule" "listen_rule" {
    name="listen-rule"
    namespace_id = azurerm_servicebus_namespace.namespace.id
    listen = true


}