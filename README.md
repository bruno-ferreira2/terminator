# terminator

Kit de análise para medir a **velocidade de encerramento de chats pelo Terminator**
no Databricks: quantos chats foram encerrados por rodada, e a que ritmo
(**chats por minuto**), separando as rodadas por **CID**.

> O Terminator é o script (rodado via terminal) que encerra em massa chats de
> clientes sem contato humano, tipicamente durante crises. Os chats encerrados
> por ele já ficam registrados no Databricks — este repositório ajuda a
> localizar esse dado e a extrair a métrica de throughput.

## O que a métrica calcula

Para cada rodada (agrupando por `CID`):

- `total_chats` — quantidade de chats encerrados na rodada
- `inicio_rodada` / `fim_rodada` — primeiro e último encerramento
- `duracao_min` — duração da rodada em minutos
- **`chats_por_minuto`** = `total_chats / duracao_min`
- `chats_por_segundo` — útil para rodadas muito curtas (< 1 min)

E a **média geral** entre todas as rodadas (média simples das taxas e também a
taxa agregada ponderada `SUM(chats) / SUM(minutos)`).

Exemplo: uma rodada que encerrou 3.000 chats em 5 minutos → `chats_por_minuto = 600`.

## Conteúdo

| Arquivo | Para quê |
|---|---|
| `sql/01_discovery.sql` | **Comece aqui.** Localiza a tabela (`canonica_chat` vs `canonica_jobs`) e descobre os nomes reais das colunas (CID, timestamp de encerramento, e o valor que marca "encerrado pelo Terminator"). |
| `sql/02_throughput_chat_level.sql` | Métrica quando **cada linha é um chat** (ex.: `canonica_chat`). |
| `sql/03_throughput_job_level.sql` | Métrica quando **cada linha é uma rodada/job** com início, fim e contagem (ex.: `canonica_jobs`). |
| `terminator_metrics.py` | Monta e executa as queries a partir de argumentos, sem editar SQL na mão. |

## Pré-requisitos / autenticação

Você precisa de acesso ao workspace do Databricks. Escolha uma opção:

- **Databricks CLI** (`>= v1.x`): `databricks auth login --host <URL> --profile <PROFILE>`
  e depois use `--profile <PROFILE>` nos comandos.
- Ou rodar os `.sql` direto no **SQL Editor / Notebook** do Databricks.

> Nota (Cursor Cloud Agents): para que um agente consiga rodar as queries
> automaticamente, adicione as credenciais do Databricks como *Secrets* no
> painel do Cursor (Cloud Agents → Secrets), por exemplo `DATABRICKS_HOST` e
> `DATABRICKS_TOKEN`. Sem isso, use `--dry-run` (só gera o SQL) e cole no SQL Editor.

## Como usar

### Passo 1 — Descobrir onde estão os dados

Rode os blocos de `sql/01_discovery.sql` no Databricks. Anote:

- `<TABELA>` — `catalogo.schema.tabela` (ex.: `canonica.chat` ou `canonica.jobs`)
- `<COL_CID>` — coluna do identificador da rodada (CID)
- `<COL_CLOSED_AT>` — timestamp de encerramento (modo chat)
- `<FILTRO_TERMINATOR>` — condição que isola o Terminator, ex.: `closed_by = 'terminator'`

### Passo 2 — Extrair a métrica

Opção A — editar o `.sql` correspondente (`02_` ou `03_`), substituir os
placeholders `<...>` e rodar.

Opção B — usar o runner (recomendado; sem editar SQL):

```bash
# Ver o SQL gerado (não precisa de credenciais)
python3 terminator_metrics.py \
  --mode chat \
  --table canonica.chat \
  --cid-col cid \
  --closed-at-col closed_at \
  --terminator-filter "closed_by = 'terminator'" \
  --dry-run

# Rodar de fato no Databricks
python3 terminator_metrics.py \
  --mode chat \
  --table canonica.chat \
  --cid-col cid \
  --closed-at-col closed_at \
  --terminator-filter "closed_by = 'terminator'" \
  --profile meu-workspace
```

Para a tabela de jobs/rodadas:

```bash
python3 terminator_metrics.py \
  --mode job \
  --table canonica.jobs \
  --cid-col cid \
  --start-col started_at \
  --end-col finished_at \
  --total-col total_chats \
  --terminator-filter "job_type = 'terminator'" \
  --profile meu-workspace
```

Use `--metric per_run|overall|timeseries|all` para escolher a saída
(`timeseries` só existe no modo chat).

## Visualização

- `per_run` → tabela/ranking de rodadas por `chats_por_minuto`.
- `overall` → um KPI único (média de chats/min).
- `timeseries` (modo chat) → gráfico de linha/barras de `chats_no_minuto` ao
  longo do tempo, uma série por `cid`. Ideal para um dashboard do Databricks
  (Lakeview) ou uma app.

## Premissas (a confirmar no Passo 1)

Como os nomes exatos de tabela e colunas ainda não foram confirmados contra o
workspace, os scripts usam **placeholders**. As premissas assumidas são:

- Existe uma coluna de **CID** identificando cada rodada.
- Existe um **timestamp de encerramento** (modo chat) ou **início+fim** (modo job).
- Existe uma forma de **isolar os chats encerrados pelo Terminator** (uma coluna
  do tipo `closed_by` / `close_reason` / `source` / `job_type`).

Se algum desses pressupostos não bater com a estrutura real, ajuste os
placeholders/argumentos conforme os resultados de `sql/01_discovery.sql`.
