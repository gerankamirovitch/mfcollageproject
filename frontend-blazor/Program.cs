using FinanceBlazor;
using FinanceBlazor.Components;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddRazorComponents().AddInteractiveServerComponents();

// Blazor обращается к тому же API, что и остальные сайты
builder.Services.AddHttpClient<ApiClient>(client =>
    client.BaseAddress = new Uri("http://localhost:5000"));

var app = builder.Build();

app.UseAntiforgery();
app.MapStaticAssets();
app.MapRazorComponents<App>().AddInteractiveServerRenderMode();

app.Run();
