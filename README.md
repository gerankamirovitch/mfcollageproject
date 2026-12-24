# Система учёта доходов и расходов

**Backend:** ASP.NET Core Minimal API (C#, .NET 10), данные в файле `data.json`.
**Frontend:** три варианта сайта с одинаковыми функциями: React, Angular, Blazor.

## Что нужно установить
- .NET SDK 10
- Node.js 24.15 или новее (нужен для React и Angular)

## Запуск

### Быстрый запуск на Windows (одна команда)

Дважды кликните `start-all.cmd` или выполните в PowerShell из корня проекта:

```powershell
.\start-all.ps1
```

Скрипт проверит .NET SDK 10, Node.js 24.15+, npm и свободные порты, при необходимости установит npm-зависимости, соберёт backend и Blazor, запустит все четыре сервиса и покажет адреса для открытия. Если что-то не так — напишет понятную причину и как исправить. Добавьте флаг `-OpenBrowser`, чтобы сразу открыть сайты в браузере.

Остановить всё: `.\stop-all.cmd` (или `.\stop-all.ps1`). Логи запуска лежат в `.run\logs`.

### Ручной запуск

Сначала всегда запускается backend (http://localhost:5000):

```bash
cd backend/FinanceApi
dotnet run
```

Затем в другом терминале любой из сайтов:

| Сайт | Команды | Адрес |
|---|---|---|
| React | `cd frontend-react`, `npm install`, `npm run dev` | http://localhost:5173 |
| Angular | `cd frontend-angular`, `npm install`, `npm start` | http://localhost:4200 |
| Blazor | `cd frontend-blazor`, `dotnet run` | http://localhost:5200 |

Все три сайта работают с одними и теми же данными.

## Предметная область
- **Category** (категория): Id, Name, Type (`income` или `expense`)
- **Transaction** (операция): Id, CategoryId, Amount, Date, Comment

В одной категории может быть много операций.

## Методы API

| Метод | Адрес | Что делает |
|---|---|---|
| GET | /api/categories | список категорий |
| POST | /api/categories | добавить категорию |
| DELETE | /api/categories/{id} | удалить категорию без операций |
| GET | /api/transactions?from=&to=&categoryId= | список операций с фильтрами |
| GET | /api/transactions/{id} | одна операция |
| POST | /api/transactions | добавить операцию |
| PUT | /api/transactions/{id} | изменить операцию |
| DELETE | /api/transactions/{id} | удалить операцию |
| GET | /api/summary?from=&to= | доходы, расходы, баланс, суммы по категориям |

Примеры запросов лежат в `backend/FinanceApi/requests.http` (открываются в Visual Studio,
а в VS Code нужен плагин REST Client).
