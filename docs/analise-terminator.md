# Análise: velocidade de encerramento de chats pelo Terminator

## Objetivo

Medir **quão rápido** o Terminator encerra chats. A métrica central é
**chats encerrados por minuto**, calculada por **rodada** (cada rodada é
identificada por um **CID**). Exemplo: uma rodada pegou 3.000 chats e os
encerrou a X chats/minuto.

Fase atual (mantida simples de propósito):
- Total de chats encerrados por rodada.
- Duração da rodada (minutos).
- Chats encerrados por minuto (por rodada e média geral).
- Separação por **CID** (rodada).

A visualização vem depois, em cima dessa base já estruturada.

## Onde está a informação

A informação de chats encerrados pelo Terminator já existe no Databricks, em
**uma de duas tabelas canônicas**:

- `canonica_chat` — hipótese principal: 1 linha por chat, com marca de
  encerramento pelo Terminator, timestamp do encerramento e o CID da rodada.
- `canonica_jobs` — hipótese alternativa: 1 linha por execução/rodada do
  script, possivelmente já com contagem de chats e timestamps de início/fim.

Ainda **não foi possível confirmar** qual das duas nem os nomes exatos das
colunas — veja "Status / bloqueio" abaixo.

## Como descobrir o schema

Depois de ter acesso ao workspace (profile autenticado), rode:

```bash
PROFILE=<seu-profile> CATALOG=<catalogo> SCHEMA=<schema> ./scripts/explorar_databricks.sh
```

O script:
1. mostra o warehouse padrão;
2. lista catálogos/schemas se você ainda não souber (rode sem CATALOG/SCHEMA);
3. procura tabelas `canonica*`;
4. roda `discover-schema` em `canonica_chat` e `canonica_jobs` (colunas, tipos, amostra).

O que procurar no resultado:
- **Flag/motivo do Terminator**: coluna que identifica que o encerramento foi
  feito pelo Terminator (ex.: `closed_by`, `close_reason`, `source`, `channel`,
  `bot_name`). Procure valores como `terminator`, `crisis`, `script`.
- **Timestamp de encerramento**: ex.: `closed_at`, `ended_at`, `finished_at`.
- **CID da rodada**: ex.: `cid`, `run_id`, `batch_id`, `job_run_id`.

## Como extrair a métrica

O modelo de query está em [`sql/terminator_chats_por_minuto.sql`](../sql/terminator_chats_por_minuto.sql).
Substitua os placeholders `<<<...>>>` pelos nomes reais e rode:

```bash
databricks --profile <seu-profile> experimental aitools tools query "$(cat sql/terminator_chats_por_minuto.sql)"
```

> Se `canonica_jobs` já tiver contagem e início/fim por rodada, a query fica
> ainda mais simples: `chats_por_minuto = total_chats / ((fim - inicio)/60)`.

### Lógica da métrica

Cálculo por rodada (CID), a partir de dados por chat:

- `chats_encerrados = COUNT(*)`
- `duracao_minutos  = (MAX(closed_at) - MIN(closed_at)) / 60`
- `chats_por_minuto = chats_encerrados / duracao_minutos`

Média geral entre rodadas: `AVG(chats_por_minuto)`, ou a taxa global agregada
`SUM(chats_encerrados) / SUM(duracao_minutos)`.

### Observações / cuidados

- **Divisão por zero**: rodadas muito rápidas podem ter `MAX == MIN`
  (duração 0). A query usa `NULLIF(..., 0)` para não quebrar. Se isso for
  comum, vale usar o par início/fim da própria rodada (de `canonica_jobs`) em
  vez do primeiro/último encerramento.
- **Granularidade do timestamp**: se `closed_at` só tiver precisão de segundos
  (ou minutos), a taxa por minuto fica menos precisa em rodadas curtas.
- **Definição de "encerrado pelo Terminator"**: confirmar o valor exato do
  filtro é o passo mais importante para o número ser confiável.

## Status / bloqueio

Nesta execução **não havia credenciais do Databricks disponíveis** no ambiente
do agente (sem profile, sem `~/.databrickscfg`, sem `DATABRICKS_HOST/TOKEN`) e
os servidores MCP `Databricks-sql` / `Nu-mcp-isa` estavam em estado de erro.
Por isso não foi possível confirmar a tabela nem os nomes de coluna reais.

Para desbloquear, escolha uma das opções:

- **CLI**: cadastrar `DATABRICKS_HOST` e `DATABRICKS_TOKEN` como secrets do
  Cloud Agent (Cursor Dashboard → Cloud Agents → Secrets) **ou** rodar
  `databricks auth login --host <URL> --profile <nome>` num ambiente interativo.
- **MCP**: reconectar/autenticar o servidor `Databricks-sql`.

Com acesso, os passos são: (1) rodar `scripts/explorar_databricks.sh`,
(2) preencher os placeholders da query, (3) extrair os números,
(4) evoluir para a visualização.
