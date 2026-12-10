import azure.functions as func
import datetime
import json
import logging
import os
from helpers import validate_orders
from azure.servicebus import ServiceBusClient, ServiceBusMessage

app = func.FunctionApp()

@app.route(route="OrderTrigger", methods=["POST"],auth_level=func.AuthLevel.ANONYMOUS)
def order_trigger(req: func.HttpRequest) -> func.HttpResponse:
    try:
        order_data = req.get_json()
    except ValueError:
        return func.HttpResponse("Invalid JSON payload", status_code=400)

    is_valid, message = validate_orders(order_data)
    if not is_valid:
        return func.HttpResponse(message, status_code=400)

    # Get the Service Bus connection string from environment variables
    sb_connection_str = os.environ.get("SERVICE_BUS_CONNECTION_STRING")
    queue_name = os.environ.get("QUEUE_NAME")

    try:
        with ServiceBusClient.from_connection_string(sb_connection_str) as client:
            sender = client.get_queue_sender(queue_name=queue_name)
            with sender:
                message = ServiceBusMessage(json.dumps(order_data))
                sender.send_messages(message)
    except Exception as e:
        logging.error(f"Error sending message to Service Bus: {e}")
        return func.HttpResponse("Failed to send order to the queue", status_code=500)

    return func.HttpResponse(
        json.dumps({"message": "Order received successfully"}),
        status_code=200,
        mimetype="application/json"
    )