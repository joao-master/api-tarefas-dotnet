#!/usr/bin/env bash
# Testes da API de Tarefas.
#
# Sobe a API numa porta separada (5099) com um banco SQLite
# temporário, faz requisições de verdade com curl e confere os
# códigos de status e o conteúdo das respostas. No final, para a
# API, sobe de novo com o mesmo banco e confere que a tarefa
# criada antes continua lá (persistência no SQLite).
#
# Como rodar, a partir da pasta do projeto:
#   bash testes/testar-api.sh
#
# Precisa de: .NET SDK 8, curl e python3 (só para ler o JSON).

set -u
cd "$(dirname "$0")/.." || exit 1

PORTA="${PORTA:-5099}"
BASE="http://localhost:$PORTA"
BANCO="${TMPDIR:-/tmp}/tarefas-teste-$$.db"
LOG="${TMPDIR:-/tmp}/tarefas-teste-$$.log"
rm -f "$BANCO" "$BANCO-shm" "$BANCO-wal" "$LOG"

PASSOU=0
FALHOU=0
API_PID=""

ok()    { PASSOU=$((PASSOU + 1)); echo "  ok    $1"; }
falha() { FALHOU=$((FALHOU + 1)); echo "  FALHA $1"; }

# confere_status "descrição" esperado obtido
confere_status() {
  if [ "$2" = "$3" ]; then ok "$1 (status $3)"; else falha "$1 (esperado $2, veio $3)"; fi
}

# Faz a requisição e guarda o status em $STATUS e o corpo em $CORPO.
# Uso: requisicao METODO CAMINHO [JSON]
requisicao() {
  local metodo="$1" caminho="$2" json="${3:-}"
  local resposta
  if [ -n "$json" ]; then
    resposta=$(curl -s -w $'\n%{http_code}' -X "$metodo" "$BASE$caminho" \
      -H "Content-Type: application/json" -d "$json")
  else
    resposta=$(curl -s -w $'\n%{http_code}' -X "$metodo" "$BASE$caminho")
  fi
  STATUS="${resposta##*$'\n'}"
  CORPO="${resposta%$'\n'*}"
}

# Lê um campo do JSON que está em $CORPO. Uso: campo titulo
campo() {
  printf '%s' "$CORPO" | python3 -c \
    'import json,sys; print(json.load(sys.stdin)[sys.argv[1]])' "$1"
}

# Diz "sim" se a lista em $CORPO tem uma tarefa com esse título.
lista_tem() {
  printf '%s' "$CORPO" | python3 -c \
    'import json,sys; titulos=[t["titulo"] for t in json.load(sys.stdin)]; print("sim" if sys.argv[1] in titulos else "nao")' "$1"
}

subir_api() {
  ASPNETCORE_URLS="$BASE" \
  ConnectionStrings__DefaultConnection="Data Source=$BANCO" \
    dotnet bin/Debug/net8.0/ApiTarefas.dll >"$LOG" 2>&1 &
  API_PID=$!
  local i
  for i in $(seq 1 60); do
    if curl -sf "$BASE/tarefas" >/dev/null 2>&1; then return 0; fi
    if ! kill -0 "$API_PID" 2>/dev/null; then
      echo "A API não subiu. Log:"
      cat "$LOG"
      exit 1
    fi
    sleep 0.5
  done
  echo "A API não respondeu em 30 segundos. Log:"
  cat "$LOG"
  exit 1
}

parar_api() {
  if [ -n "$API_PID" ]; then
    kill "$API_PID" 2>/dev/null
    wait "$API_PID" 2>/dev/null
    API_PID=""
  fi
}

limpar() {
  parar_api
  rm -f "$BANCO" "$BANCO-shm" "$BANCO-wal" "$LOG"
}
trap limpar EXIT

echo "Compilando o projeto..."
if ! dotnet build --nologo -v q >/dev/null; then
  echo "FALHA na compilação (dotnet build)."
  exit 1
fi
ok "dotnet build"

echo "Subindo a API em $BASE (banco temporário)..."
subir_api

requisicao GET /tarefas
confere_status "GET /tarefas com banco vazio" 200 "$STATUS"
if [ "$CORPO" = "[]" ]; then ok "lista começa vazia"; else falha "lista deveria começar vazia, veio: $CORPO"; fi

requisicao POST /tarefas '{"titulo":"Estudar EF Core","descricao":"SQLite na API de tarefas"}'
confere_status "POST /tarefas cria tarefa" 201 "$STATUS"
ID=$(campo id)
if [ -n "$ID" ] && [ "$ID" != "0" ]; then ok "banco gerou o id ($ID)"; else falha "id não foi gerado: $CORPO"; fi

requisicao POST /tarefas '{"titulo":"   ","descricao":"sem título"}'
confere_status "POST com título em branco é recusado" 400 "$STATUS"

requisicao POST /tarefas '{}'
confere_status "POST sem título é recusado" 400 "$STATUS"

requisicao GET "/tarefas/$ID"
confere_status "GET /tarefas/$ID busca a tarefa" 200 "$STATUS"
if [ "$(campo titulo)" = "Estudar EF Core" ]; then ok "título confere"; else falha "título veio errado: $CORPO"; fi

requisicao GET /tarefas/999999
confere_status "GET de id que não existe" 404 "$STATUS"

requisicao PUT "/tarefas/$ID" '{"titulo":"Estudar EF Core (editado)","descricao":"SQLite na API de tarefas","concluida":true}'
confere_status "PUT edita e conclui a tarefa" 200 "$STATUS"
if [ "$(campo concluida)" = "True" ]; then ok "tarefa ficou concluída"; else falha "concluida não virou true: $CORPO"; fi

requisicao PUT "/tarefas/$ID" '{"titulo":"","descricao":"x","concluida":false}'
confere_status "PUT com título vazio é recusado" 400 "$STATUS"

requisicao PUT /tarefas/999999 '{"titulo":"Nada","descricao":"","concluida":false}'
confere_status "PUT de id que não existe" 404 "$STATUS"

requisicao GET /tarefas
confere_status "GET /tarefas depois de criar" 200 "$STATUS"
if [ "$(lista_tem 'Estudar EF Core (editado)')" = "sim" ]; then ok "lista mostra a tarefa editada"; else falha "lista não mostra a tarefa editada: $CORPO"; fi

# CORS: o navegador do painel (porta 5173) faz essa pergunta antes
# de mandar o POST. A resposta tem que liberar a origem do painel.
CABECALHOS=$(curl -s -i -X OPTIONS "$BASE/tarefas" \
  -H "Origin: http://localhost:5173" \
  -H "Access-Control-Request-Method: POST" \
  -H "Access-Control-Request-Headers: content-type")
if printf '%s' "$CABECALHOS" | grep -qi "access-control-allow-origin: http://localhost:5173"; then
  ok "CORS libera o painel em localhost:5173"
else
  falha "CORS não liberou localhost:5173"
fi

requisicao GET /swagger/index.html
confere_status "Swagger abre em /swagger" 200 "$STATUS"

requisicao POST /tarefas '{"titulo":"Tarefa que fica","descricao":"para testar a persistência"}'
confere_status "POST da tarefa de persistência" 201 "$STATUS"

requisicao DELETE "/tarefas/$ID"
confere_status "DELETE apaga a primeira tarefa" 204 "$STATUS"

requisicao DELETE "/tarefas/$ID"
confere_status "DELETE de novo no mesmo id" 404 "$STATUS"

echo "Parando a API e subindo de novo com o mesmo banco..."
parar_api
if [ -f "$BANCO" ]; then ok "arquivo do banco SQLite existe"; else falha "arquivo do banco não foi criado"; fi
subir_api

requisicao GET /tarefas
confere_status "GET /tarefas depois de reiniciar a API" 200 "$STATUS"
if [ "$(lista_tem 'Tarefa que fica')" = "sim" ]; then
  ok "tarefa continua no banco depois de reiniciar (persistência)"
else
  falha "tarefa sumiu depois de reiniciar: $CORPO"
fi
if [ "$(lista_tem 'Estudar EF Core (editado)')" = "nao" ]; then
  ok "tarefa apagada não voltou"
else
  falha "tarefa apagada voltou depois de reiniciar: $CORPO"
fi

echo
echo "Resultado: $PASSOU passaram, $FALHOU falharam."
[ "$FALHOU" -eq 0 ]
