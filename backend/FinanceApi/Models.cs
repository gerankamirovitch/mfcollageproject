namespace FinanceApi;

// Тип категории: доход или расход
public enum CategoryType { Income, Expense }

// Категория (Зарплата, Продукты и т.д.)
public record Category(int Id, string Name, CategoryType Type);

// Операция. Доход это или расход, определяется её категорией
public record Transaction(int Id, int CategoryId, decimal Amount, DateOnly Date, string Comment);

// Данные, которые присылает клиент (без Id)
public record CategoryRequest(string? Name, CategoryType? Type);
public record TransactionRequest(int CategoryId, decimal Amount, DateOnly? Date, string? Comment);

// Отчёт за период
public record CategoryTotal(int CategoryId, string Name, CategoryType Type, decimal Total);
public record Summary(decimal Income, decimal Expense, decimal Balance, List<CategoryTotal> ByCategory);
