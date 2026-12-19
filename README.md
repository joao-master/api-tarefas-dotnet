# API de Tarefas — C# e ASP.NET Core

API REST de tarefas feita com C# e ASP.NET Core (.NET 8), usando
Minimal APIs. Dá para criar, listar, buscar, atualizar e apagar
tarefas, com validação de dados e códigos de status HTTP corretos.

![API de Tarefas](preview.png)

As tarefas ficam salvas num banco SQLite, usando Entity Framework
Core. Antes elas ficavam numa lista em memória e sumiam quando a
API parava. Agora, ao parar e rodar de novo, as tarefas continuam lá.

## Tecnologias

- C#
- ASP.NET Core (.NET 8) — Minimal APIs
- Entity Framework Core com SQLite (banco de dados)
- Swagger (página de testes da API)

## Como rodar

Pré-requisito: [.NET SDK 8](https://dotnet.microsoft.com/download) instalado.

```bash
dotnet run
```

A API sobe em `http://localhost:5012`. Para testar pelo navegador,
abra `http://localhost:5012/swagger`. Lá dá para chamar todos os
endpoints clicando, sem precisar de outra ferramenta.

Na primeira execução, a API cria o arquivo `tarefas.db` na pasta do
projeto. É nele que as tarefas ficam salvas. Se quiser começar do
zero, pare a API, apague o `tarefas.db` e rode de novo.

## Endpoints

| Método | Rota           | O que faz                  |
|--------|----------------|----------------------------|
| GET    | /tarefas       | Lista todas as tarefas     |
| GET    | /tarefas/{id}  | Busca uma tarefa pelo id   |
| POST   | /tarefas       | Cria uma tarefa nova       |
| PUT    | /tarefas/{id}  | Atualiza uma tarefa        |
| DELETE | /tarefas/{id}  | Apaga uma tarefa           |

Exemplo de corpo para criar uma tarefa (POST /tarefas):

```json
{
  "titulo": "Estudar C#",
  "descricao": "Revisar classes e listas"
}
```

O título é obrigatório: sem ele, a API responde 400. Id que não
existe responde 404.

Testando pelo terminal, com a API rodando:

```bash
curl http://localhost:5012/tarefas
curl -X POST http://localhost:5012/tarefas \
  -H "Content-Type: application/json" \
  -d '{"titulo":"Estudar C#","descricao":"EF Core com SQLite"}'
```

## Testes

O script `testes/testar-api.sh` sobe a API numa porta separada com
um banco temporário, faz as requisições (criar, listar, editar,
concluir, apagar, título vazio, id que não existe) e ainda para e
sobe a API de novo para conferir que os dados ficaram no banco.

```bash
bash testes/testar-api.sh
```

Precisa de curl e python3, além do .NET SDK.

## Ligando no painel React

Esta API foi feita para trabalhar junto com o meu Painel de Tarefas
em React. A API já libera o CORS para o painel rodando em
`http://localhost:5173` (e na 4173, do `npm run preview`). No
painel, basta apontar o `VITE_API_URL` para
`http://localhost:5012`. O passo a passo dos dois juntos está no
README do painel.

## Estrutura

- `Program.cs` — configuração da aplicação e os endpoints da API
- `Models/Tarefa.cs` — classe que representa uma tarefa
- `Data/AppDbContext.cs` — ligação com o banco: cada `DbSet` vira
  uma tabela no SQLite
- `appsettings.json` — string de conexão do banco
  (`Data Source=tarefas.db`)
- `testes/testar-api.sh` — testes da API com curl

## Conceitos usados

- Classes e propriedades
- Minimal APIs (`MapGet`, `MapPost`, `MapPut`, `MapDelete`)
- Entity Framework Core: `DbContext`, `DbSet`, `FindAsync`,
  `SaveChangesAsync`
- SQLite como banco de dados em arquivo
- Validação de entrada e códigos de status (200, 201, 204, 400, 404)
- CORS para o front-end em outra porta conseguir chamar a API

O banco é criado com `EnsureCreated()` na subida da API. Num projeto
maior, o passo seguinte é usar migrations do EF Core para controlar
as mudanças na estrutura do banco.
