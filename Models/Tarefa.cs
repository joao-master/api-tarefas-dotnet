namespace ApiTarefas.Models;

// Classe que representa uma tarefa.
// Cada propriedade vira um campo no JSON que a API recebe e devolve.
public class Tarefa
{
    public int Id { get; set; }
    public string Titulo { get; set; } = string.Empty;
    public string? Descricao { get; set; }
    public bool Concluida { get; set; }
    public DateTime CriadaEm { get; set; }
}
