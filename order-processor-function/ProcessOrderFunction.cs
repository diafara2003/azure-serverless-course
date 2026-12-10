using System.Text.Json;
using System.Text.Json.Serialization;
using Azure.Messaging.ServiceBus;
using Microsoft.Azure.Functions.Worker;
using Microsoft.Extensions.Logging;

namespace OrderProcessor;

public class ProcessOrderFunction(ILogger<ProcessOrderFunction> logger)
{
    private static readonly JsonSerializerOptions JsonOptions = new() { WriteIndented = true };

    // Se ejecuta una vez por cada mensaje que llega a la cola.
    //  - %QUEUE_NAME% y las conexiones salen de los app settings que define Terraform.
    //  - Lo que devuelve el método se guarda como blob en %BlobContainerName%/{MessageId}.json.
    //    Usar el MessageId como nombre hace que un reintento sobrescriba el mismo archivo
    //    en vez de crear un comprobante duplicado.
    [Function(nameof(ProcessOrderFunction))]
    [BlobOutput("%BlobContainerName%/{MessageId}.json", Connection = "ReceiptsStorageConnectionString")]
    public async Task<string> Run(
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

        logger.LogInformation(
            "Orden {MessageId} de {CustomerName} procesada: {ItemCount} ítems, total {TotalAmount}",
            message.MessageId, order.CustomerName, order.Items.Count, order.TotalAmount);

            //update to the blob
            var blobName = Environment.GetEnvironmentVariable("BlobContainerName");
            var blobConnectionString = Environment.GetEnvironmentVariable("ReceiptsStorageConnectionString");

var blobServiceClient = new Azure.Storage.Blobs.BlobServiceClient(blobConnectionString);
var blobContainerClient = blobServiceClient.GetBlobContainerClient(blobName);
await blobContainerClient.CreateIfNotExistsAsync();


var blobClient = $"order-{order.CustomerName}-{message.MessageId}.json";
var blobClient = blobContainerClient.GetBlobClient(blobClient);

using (var stream = new MemoryStream(Encoding.UTF8.GetBytes(JsonSerializer.Serialize(receipt, JsonOptions)))){
    await blobClient.UploadAsync(stream, overwrite: true);
}

            //complete the message
            await message.CompleteMessageAsync();

      
        return JsonSerializer.Serialize(receipt, JsonOptions);
    }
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
