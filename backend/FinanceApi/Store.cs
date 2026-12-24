using System.Text.Json;
using System.Text.Json.Serialization;

namespace FinanceApi;

// Всё, что сохраняется в файл
public class Database
{
    public List<Category> Categories { get; set; } = new();
    public List<Transaction> Transactions { get; set; } = new();
    public int NextCategoryId { get; set; } = 1;
    public int NextTransactionId { get; set; } = 1;
}

// Простое хранилище в JSON-файле
public class Store
{
    private readonly string _path;
    private readonly object _lock = new();
    private readonly Database _db;
    private static readonly JsonSerializerOptions Options = new()
    {
        WriteIndented = true,
        Converters = { new JsonStringEnumConverter() }
    };

    public Store(string path)
    {
        _path = path;
        if (File.Exists(path))
        {
            _db = JsonSerializer.Deserialize<Database>(File.ReadAllText(path), Options) ?? new Database();
            return;
        }

        // Первый запуск: создаём стандартные категории
        _db = new Database();
        foreach (var (name, type) in new[]
        {
            ("Зарплата", CategoryType.Income),
            ("Подработка", CategoryType.Income),
            ("Продукты", CategoryType.Expense),
            ("Транспорт", CategoryType.Expense),
            ("Жильё", CategoryType.Expense),
            ("Развлечения", CategoryType.Expense)
        })
        {
            _db.Categories.Add(new Category(_db.NextCategoryId++, name, type));
        }
        Save();
    }

    // Чтение и изменение выполняются под блокировкой, чтобы запросы не мешали друг другу
    public T Read<T>(Func<Database, T> action)
    {
        lock (_lock) return action(_db);
    }

    public T Write<T>(Func<Database, T> action)
    {
        lock (_lock)
        {
            var result = action(_db);
            Save();
            return result;
        }
    }

    private void Save()
    {
        var temp = _path + ".tmp";
        File.WriteAllText(temp, JsonSerializer.Serialize(_db, Options));
        File.Move(temp, _path, overwrite: true);
    }
}
