using ApiTarefas.Models;
using Microsoft.EntityFrameworkCore;

namespace ApiTarefas.Data;

// Ponte entre o código C# e o banco SQLite.
// Cada DbSet vira uma tabela no banco: aqui, a tabela Tarefas,
// com uma coluna para cada propriedade da classe Tarefa.
public class AppDbContext : DbContext
{
    public AppDbContext(DbContextOptions<AppDbContext> options)
        : base(options)
    {
    }

    public DbSet<Tarefa> Tarefas => Set<Tarefa>();
}
