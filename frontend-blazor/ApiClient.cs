using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace FinanceBlazor;

// Все обращения к API собраны здесь
public class ApiClient(HttpClient http)
{
    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web)
    {
        Converters = { new JsonStringEnumConverter(JsonNamingPolicy.CamelCase) }
    };

    public Task<List<Category>> GetCategories() => Get<List<Category>>("/api/categories");

    public Task<List<Transaction>> GetTransactions(string query) =>
        Get<List<Transaction>>($"/api/transactions?{query}");

    public Task<Summary> GetSummary(string query) => Get<Summary>($"/api/summary?{query}");

    public async Task AddCategory(string name, CategoryType type) =>
        await Check(await http.PostAsJsonAsync("/api/categories", new { name, type }, Json));

    public async Task DeleteCategory(int id) =>
        await Check(await http.DeleteAsync($"/api/categories/{id}"));

    public async Task SaveTransaction(int? id, TransactionRequest data) =>
        await Check(id is null
            ? await http.PostAsJsonAsync("/api/transactions", data, Json)
            : await http.PutAsJsonAsync($"/api/transactions/{id}", data, Json));

    public async Task DeleteTransaction(int id) =>
        await Check(await http.DeleteAsync($"/api/transactions/{id}"));

    private async Task<T> Get<T>(string url)
    {
        var response = await http.GetAsync(url);
        await Check(response);
        return (await response.Content.ReadFromJsonAsync<T>(Json))!;
    }

    // Если сервер вернул ошибку, превращаем её в понятное сообщение
    private static async Task Check(HttpResponseMessage response)
    {
        if (response.IsSuccessStatusCode) return;

        var message = $"Ошибка сервера ({(int)response.StatusCode})";
        var body = await response.Content.ReadAsStringAsync();
        if (body.StartsWith('{'))
        {
            using var document = JsonDocument.Parse(body);
            var root = document.RootElement;
            if (root.TryGetProperty("errors", out var errors))
                message = string.Join(", ", errors.EnumerateObject()
                    .SelectMany(p => p.Value.EnumerateArray())
                    .Select(v => v.GetString()));
            else if (root.TryGetProperty("title", out var title))
                message = title.GetString() ?? message;
        }
        throw new InvalidOperationException(message);
    }
}
