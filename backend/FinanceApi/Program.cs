using System.Text.Json;
using System.Text.Json.Serialization;
using FinanceApi;

var builder = WebApplication.CreateBuilder(args);

// Перечисления в JSON передаются строками: "income" / "expense"
builder.Services.ConfigureHttpJsonOptions(o =>
    o.SerializerOptions.Converters.Add(
        new JsonStringEnumConverter(JsonNamingPolicy.CamelCase, allowIntegerValues: false)));

builder.Services.AddSingleton(new Store(Path.Combine(builder.Environment.ContentRootPath, "data.json")));

var app = builder.Build();

// ---------- Категории ----------
var categories = app.MapGroup("/api/categories");

categories.MapGet("/", (Store store) =>
    store.Read(db => Results.Ok(db.Categories.ToList())));

categories.MapPost("/", (CategoryRequest request, Store store) =>
    store.Write(db =>
    {
        var name = request.Name?.Trim();
        if (string.IsNullOrEmpty(name)) return Error("name", "Укажите название категории");
        if (request.Type is not { } type) return Error("type", "Укажите тип: income или expense");
        if (db.Categories.Any(c => c.Type == type && c.Name.Equals(name, StringComparison.OrdinalIgnoreCase)))
            return Error("name", "Такая категория уже есть");

        var category = new Category(db.NextCategoryId++, name, type);
        db.Categories.Add(category);
        return Results.Created($"/api/categories/{category.Id}", category);
    }));

categories.MapDelete("/{id:int}", (int id, Store store) =>
    store.Write(db =>
    {
        if (db.Transactions.Any(t => t.CategoryId == id))
            return Results.Conflict(new { title = "Нельзя удалить категорию, в которой есть операции" });
        return db.Categories.RemoveAll(c => c.Id == id) > 0 ? Results.NoContent() : Results.NotFound();
    }));

// ---------- Операции ----------
var transactions = app.MapGroup("/api/transactions");

// GET /api/transactions?from=2026-12-01&to=2026-12-31&categoryId=3
transactions.MapGet("/", (DateOnly? from, DateOnly? to, int? categoryId, Store store) =>
    store.Read(db => Results.Ok(Filter(db, from, to)
        .Where(t => categoryId is null || t.CategoryId == categoryId)
        .OrderByDescending(t => t.Date)
        .ThenByDescending(t => t.Id)
        .ToList())));

transactions.MapGet("/{id:int}", (int id, Store store) =>
    store.Read(db => db.Transactions.FirstOrDefault(t => t.Id == id) is { } found
        ? Results.Ok(found)
        : Results.NotFound()));

transactions.MapPost("/", (TransactionRequest request, Store store) =>
    store.Write(db =>
    {
        if (Validate(db, request) is { } error) return error;

        var item = new Transaction(db.NextTransactionId++, request.CategoryId, request.Amount,
            request.Date!.Value, request.Comment?.Trim() ?? "");
        db.Transactions.Add(item);
        return Results.Created($"/api/transactions/{item.Id}", item);
    }));

transactions.MapPut("/{id:int}", (int id, TransactionRequest request, Store store) =>
    store.Write(db =>
    {
        var index = db.Transactions.FindIndex(t => t.Id == id);
        if (index < 0) return Results.NotFound();
        if (Validate(db, request) is { } error) return error;

        var item = new Transaction(id, request.CategoryId, request.Amount,
            request.Date!.Value, request.Comment?.Trim() ?? "");
        db.Transactions[index] = item;
        return Results.Ok(item);
    }));

transactions.MapDelete("/{id:int}", (int id, Store store) =>
    store.Write(db =>
        db.Transactions.RemoveAll(t => t.Id == id) > 0 ? Results.NoContent() : Results.NotFound()));

// ---------- Отчёт ----------
app.MapGet("/api/summary", (DateOnly? from, DateOnly? to, Store store) =>
    store.Read(db =>
    {
        var byCategory = Filter(db, from, to)
            .GroupBy(t => t.CategoryId)
            .Select(g =>
            {
                var category = db.Categories.First(c => c.Id == g.Key);
                return new CategoryTotal(category.Id, category.Name, category.Type, g.Sum(t => t.Amount));
            })
            .OrderByDescending(c => c.Total)
            .ToList();

        var income = byCategory.Where(c => c.Type == CategoryType.Income).Sum(c => c.Total);
        var expense = byCategory.Where(c => c.Type == CategoryType.Expense).Sum(c => c.Total);
        return Results.Ok(new Summary(income, expense, income - expense, byCategory));
    }));

app.Run();

// ---------- Вспомогательные функции ----------
static IEnumerable<Transaction> Filter(Database db, DateOnly? from, DateOnly? to) =>
    db.Transactions.Where(t => (from is null || t.Date >= from) && (to is null || t.Date <= to));

static IResult? Validate(Database db, TransactionRequest request)
{
    if (request.Amount <= 0) return Error("amount", "Сумма должна быть больше нуля");
    if (request.Date is null) return Error("date", "Укажите дату");
    if (!db.Categories.Any(c => c.Id == request.CategoryId)) return Error("categoryId", "Категория не найдена");
    return null;
}

static IResult Error(string field, string message) =>
    Results.ValidationProblem(new Dictionary<string, string[]> { [field] = new[] { message } });
