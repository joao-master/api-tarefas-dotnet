using ApiTarefas.Data;
using ApiTarefas.Models;
using Microsoft.EntityFrameworkCore;

var builder = WebApplication.CreateBuilder(args);

// Banco de dados: SQLite com Entity Framework Core.
// A string de conexão fica no appsettings.json
// ("ConnectionStrings:DefaultConnection"). O arquivo do banco
// (tarefas.db) é criado na pasta do projeto na primeira execução
// e as tarefas continuam lá depois que a API para.
var connectionString = builder.Configuration.GetConnectionString("DefaultConnection")
    ?? "Data Source=tarefas.db";
builder.Services.AddDbContext<AppDbContext>(options =>
    options.UseSqlite(connectionString));

// CORS: libera o painel React (que roda em outra porta no
// navegador) a chamar esta API. Sem isso o navegador bloqueia
// as chamadas do painel.
builder.Services.AddCors(options =>
{
    options.AddPolicy("PainelReact", policy =>
    {
        policy.WithOrigins(
                "http://localhost:5173",
                "http://127.0.0.1:5173",
                "http://localhost:4173",
                "http://127.0.0.1:4173")
            .AllowAnyHeader()
            .AllowAnyMethod();
    });
});

// Swagger: gera a página de testes da API em /swagger
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

var app = builder.Build();

app.UseCors("PainelReact");
app.UseSwagger();
app.UseSwaggerUI();

// Cria o arquivo do banco e a tabela Tarefas se ainda não existirem.
// Num projeto maior, em vez disso, o comum é usar migrations do
// EF Core para controlar as mudanças no banco.
using (var scope = app.Services.CreateScope())
{
    var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
    db.Database.EnsureCreated();
}

// GET /tarefas — lista todas as tarefas
app.MapGet("/tarefas", async (AppDbContext db) =>
    Results.Ok(await db.Tarefas.OrderBy(t => t.Id).ToListAsync()));

// GET /tarefas/{id} — busca uma tarefa pelo id
app.MapGet("/tarefas/{id}", async (int id, AppDbContext db) =>
{
    var tarefa = await db.Tarefas.FindAsync(id);
    return tarefa is null
        ? Results.NotFound(new { erro = "Tarefa não encontrada." })
        : Results.Ok(tarefa);
});

// POST /tarefas — cria uma tarefa nova
app.MapPost("/tarefas", async (Tarefa nova, AppDbContext db) =>
{
    if (string.IsNullOrWhiteSpace(nova.Titulo))
        return Results.BadRequest(new { erro = "O título é obrigatório." });

    nova.Id = 0; // quem gera o id é o banco
    nova.Concluida = false;
    nova.CriadaEm = DateTime.Now;
    db.Tarefas.Add(nova);
    await db.SaveChangesAsync();

    return Results.Created($"/tarefas/{nova.Id}", nova);
});

// PUT /tarefas/{id} — atualiza uma tarefa existente
app.MapPut("/tarefas/{id}", async (int id, Tarefa dados, AppDbContext db) =>
{
    var tarefa = await db.Tarefas.FindAsync(id);
    if (tarefa is null)
        return Results.NotFound(new { erro = "Tarefa não encontrada." });

    if (string.IsNullOrWhiteSpace(dados.Titulo))
        return Results.BadRequest(new { erro = "O título é obrigatório." });

    tarefa.Titulo = dados.Titulo;
    tarefa.Descricao = dados.Descricao;
    tarefa.Concluida = dados.Concluida;
    await db.SaveChangesAsync();

    return Results.Ok(tarefa);
});

// DELETE /tarefas/{id} — apaga uma tarefa
app.MapDelete("/tarefas/{id}", async (int id, AppDbContext db) =>
{
    var tarefa = await db.Tarefas.FindAsync(id);
    if (tarefa is null)
        return Results.NotFound(new { erro = "Tarefa não encontrada." });

    db.Tarefas.Remove(tarefa);
    await db.SaveChangesAsync();
    return Results.NoContent();
});

app.Run();
