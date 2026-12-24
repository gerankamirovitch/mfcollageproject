namespace FinanceBlazor;

public enum CategoryType { Income, Expense }

public record Category(int Id, string Name, CategoryType Type);
public record Transaction(int Id, int CategoryId, decimal Amount, DateOnly Date, string Comment);
public record TransactionRequest(int CategoryId, decimal Amount, DateOnly Date, string Comment);
public record CategoryTotal(int CategoryId, string Name, CategoryType Type, decimal Total);
public record Summary(decimal Income, decimal Expense, decimal Balance, List<CategoryTotal> ByCategory);
