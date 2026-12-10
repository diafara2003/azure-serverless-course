using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using Azure.Messaging.ServiceBus;
using Azure.Storage.Blobs;
using Microsoft.Azure.Functions.Worker;
using Microsoft.Extensions.Logging;

namespace OrderProcessor;

public class ProcessOrderFunction(ILogger<ProcessOrderFunction> logger)
{
    private static readonly JsonSerializerOptions JsonOptions = new() { WriteIndented = true };

    // Se ejecuta una vez por cada mensaje que llega a la cola.
    //  - %QUEUE_NAME% y la conexión salen de los app settings que define Terraform.
    //  - El comprobante se sube con el SDK de Storage a <BlobContainerName>/{MessageId}.json.
    //    Usar el MessageId como nombre hace que un reintento sobrescriba el mismo archivo
    //    en vez de crear un comprobante duplicado.
    //  - No se completa el mensaje a mano: el runtime lo completa cuando el método termina
    //    sin errores (autoCompleteMessages = true por defecto).
    [Function(nameof(ProcessOrderFunction))]
    public async Task Run(
        [ServiceBusTrigger("%QUEUE_NAME%", Connection = "ServiceBusConnectionString")]
        ServiceBusReceivedMessage message)
    {
        // Si el JSON es inválido se lanza una excepción: Service Bus reintenta el mensaje
        // y, tras max_delivery_count (10) intentos, lo mueve a la dead-letter queue.
        var order = JsonSerializer.Deserialize<OrderMessage>(message.Body)
            ?? throw new InvalidOperationException($"Mensaje {message.MessageId} sin contenido.");

        var receipt = new Receipt(
            ReceiptId: message.MessageId,
            ProcessedAtUtc: DateTimeOffset.UtcNow,
            CustomerName: order.CustomerName,
            Email: order.Email,
            OrderDate: order.OrderDate,
            Items: order.Items,
            TotalAmount: order.TotalAmount);

        var containerName = RequiredSetting("BlobContainerName");
        var connectionString = RequiredSetting("ReceiptsStorageConnectionString");

        var container = new BlobContainerClient(connectionString, containerName);
        var blob = container.GetBlobClient($"{message.MessageId}.json"); // sin datos personales en el nombre

        var json = JsonSerializer.Serialize(receipt, JsonOptions);
        await blob.UploadAsync(new BinaryData(Encoding.UTF8.GetBytes(json)), overwrite: true);

        logger.LogInformation(
            "Orden {MessageId} procesada: {ItemCount} ítems, total {TotalAmount}. Comprobante {BlobName}",
            message.MessageId, order.Items.Count, order.TotalAmount, blob.Name);
    }

    // Falla con un mensaje claro si falta el app setting, en vez de un error confuso del SDK.
    private static string RequiredSetting(string name) =>
        Environment.GetEnvironmentVariable(name)
        ?? throw new InvalidOperationException($"Falta el app setting '{name}'.");
}

// Forma del mensaje que publica order-api-function (los nombres siguen el JSON de la API).
public record OrderMessage(
    [property: JsonPropertyName("customerName")] string CustomerName,
    [property: JsonPropertyName("email")] string Email,
    [property: JsonPropertyName("items")] List<OrderItem> Items,
    [property: JsonPropertyName("total_amount")] decimal TotalAmount,
    [property: JsonPropertyName("orderDate")] string OrderDate);

public record OrderItem(
    [property: JsonPropertyName("productId")] string ProductId,
    [property: JsonPropertyName("quantity")] int Quantity,
    [property: JsonPropertyName("price")] decimal Price);

// Comprobante que queda guardado en el contenedor de receipts.
public record Receipt(
    string ReceiptId,
    DateTimeOffset ProcessedAtUtc,
    string CustomerName,
    string Email,
    string OrderDate,
    List<OrderItem> Items,
    decimal TotalAmount);
