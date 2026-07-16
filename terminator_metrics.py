#!/usr/bin/env python3
"""
terminator_metrics.py

Gera (e opcionalmente executa) as queries que medem a velocidade de
encerramento de chats pelo Terminator: chats por minuto, por rodada (CID),
e a media geral entre rodadas.

Em vez de editar SQL na mao, voce passa os nomes reais de tabela/colunas
(confirmados com sql/01_discovery.sql) como argumentos. O script monta a
query e a executa no Databricks via CLI:

    databricks experimental aitools tools query "<sql>" --profile <profile>

Use --dry-run para apenas imprimir o SQL gerado (nao precisa de credenciais).

Exemplos
--------
# 1) Ver o SQL sem rodar nada (tabela no nivel de chat)
python terminator_metrics.py \
    --mode chat \
    --table canonica.chat \
    --cid-col cid \
    --closed-at-col closed_at \
    --terminator-filter "closed_by = 'terminator'" \
    --dry-run

# 2) Rodar de fato no Databricks
python terminator_metrics.py \
    --mode chat \
    --table canonica.chat \
    --cid-col cid \
    --closed-at-col closed_at \
    --terminator-filter "closed_by = 'terminator'" \
    --profile meu-workspace

# 3) Tabela no nivel de job/rodada (canonica_jobs)
python terminator_metrics.py \
    --mode job \
    --table canonica.jobs \
    --cid-col cid \
    --start-col started_at \
    --end-col finished_at \
    --total-col total_chats \
    --terminator-filter "job_type = 'terminator'" \
    --profile meu-workspace
"""
import argparse
import shutil
import subprocess
import sys


def build_chat_sql(table, cid_col, closed_at_col, terminator_filter, metric):
    """SQL para tabela onde cada linha e um chat encerrado."""
    where = f"WHERE {terminator_filter}\n    AND {closed_at_col} IS NOT NULL"

    base_cte = f"""WITH terminator_chats AS (
  SELECT
    CAST({cid_col} AS STRING) AS cid,
    {closed_at_col}           AS closed_at
  FROM {table}
  {where}
),
por_rodada AS (
  SELECT
    cid,
    COUNT(*)       AS total_chats,
    MIN(closed_at) AS inicio_rodada,
    MAX(closed_at) AS fim_rodada,
    (unix_timestamp(MAX(closed_at)) - unix_timestamp(MIN(closed_at))) / 60.0 AS duracao_min
  FROM terminator_chats
  GROUP BY cid
)"""

    per_run = base_cte + """
SELECT
  cid,
  total_chats,
  inicio_rodada,
  fim_rodada,
  ROUND(duracao_min, 2)                               AS duracao_min,
  ROUND(total_chats / NULLIF(duracao_min, 0), 2)      AS chats_por_minuto,
  ROUND(total_chats / NULLIF(duracao_min * 60, 0), 2) AS chats_por_segundo
FROM por_rodada
ORDER BY inicio_rodada DESC;"""

    overall = base_cte + """
SELECT
  COUNT(*)                                                 AS qtd_rodadas,
  SUM(total_chats)                                         AS total_chats,
  ROUND(AVG(total_chats / NULLIF(duracao_min, 0)), 2)      AS media_chats_por_minuto,
  ROUND(SUM(total_chats) / NULLIF(SUM(duracao_min), 0), 2) AS chats_por_minuto_agregado
FROM por_rodada;"""

    timeseries = f"""SELECT
  CAST({cid_col} AS STRING)               AS cid,
  date_trunc('MINUTE', {closed_at_col})   AS minuto,
  COUNT(*)                                AS chats_no_minuto
FROM {table}
{where}
GROUP BY CAST({cid_col} AS STRING), date_trunc('MINUTE', {closed_at_col})
ORDER BY cid, minuto;"""

    return {"per_run": per_run, "overall": overall, "timeseries": timeseries}


def build_job_sql(table, cid_col, start_col, end_col, total_col, terminator_filter, metric):
    """SQL para tabela onde cada linha ja e uma rodada (job) do Terminator."""
    where = f"WHERE {terminator_filter}\n  " if terminator_filter else ""

    base_cte = f"""WITH rodadas AS (
  SELECT
    CAST({cid_col} AS STRING) AS cid,
    {start_col}               AS inicio_rodada,
    {end_col}                 AS fim_rodada,
    {total_col}               AS total_chats,
    (unix_timestamp({end_col}) - unix_timestamp({start_col})) / 60.0 AS duracao_min
  FROM {table}
  {where})"""

    per_run = base_cte + """
SELECT
  cid,
  total_chats,
  inicio_rodada,
  fim_rodada,
  ROUND(duracao_min, 2)                               AS duracao_min,
  ROUND(total_chats / NULLIF(duracao_min, 0), 2)      AS chats_por_minuto,
  ROUND(total_chats / NULLIF(duracao_min * 60, 0), 2) AS chats_por_segundo
FROM rodadas
ORDER BY inicio_rodada DESC;"""

    overall = base_cte + """
SELECT
  COUNT(*)                                                 AS qtd_rodadas,
  SUM(total_chats)                                         AS total_chats,
  ROUND(AVG(total_chats / NULLIF(duracao_min, 0)), 2)      AS media_chats_por_minuto,
  ROUND(SUM(total_chats) / NULLIF(SUM(duracao_min), 0), 2) AS chats_por_minuto_agregado
FROM rodadas;"""

    return {"per_run": per_run, "overall": overall}


def run_query(sql, profile):
    """Executa uma query via CLI do Databricks (aitools query)."""
    if shutil.which("databricks") is None:
        sys.exit(
            "ERRO: CLI 'databricks' nao encontrado no PATH. "
            "Instale o CLI ou use --dry-run."
        )
    cmd = [
        "databricks", "experimental", "aitools", "tools", "query", sql,
        "--profile", profile,
    ]
    print(f"\n$ databricks experimental aitools tools query <sql> --profile {profile}")
    result = subprocess.run(cmd)
    return result.returncode


def main():
    p = argparse.ArgumentParser(
        description="Metricas de velocidade de encerramento do Terminator (chats/min por CID).",
    )
    p.add_argument("--mode", choices=["chat", "job"], required=True,
                   help="chat = 1 linha por chat encerrado; job = 1 linha por rodada.")
    p.add_argument("--table", required=True,
                   help="catalogo.schema.tabela (ex.: canonica.chat).")
    p.add_argument("--cid-col", required=True,
                   help="Coluna que identifica a rodada (CID).")
    p.add_argument("--metric", choices=["per_run", "overall", "timeseries", "all"],
                   default="all", help="Qual metrica gerar (default: all).")

    # modo chat
    p.add_argument("--closed-at-col", help="[modo chat] timestamp de encerramento.")
    # modo job
    p.add_argument("--start-col", help="[modo job] timestamp de inicio da rodada.")
    p.add_argument("--end-col", help="[modo job] timestamp de fim da rodada.")
    p.add_argument("--total-col", help="[modo job] coluna com o total de chats.")

    p.add_argument("--terminator-filter", default="",
                   help="Condicao WHERE que isola o Terminator "
                        "(ex.: \"closed_by = 'terminator'\"). "
                        "Obrigatoria no modo chat.")
    p.add_argument("--profile", help="Profile do Databricks CLI (obrigatorio sem --dry-run).")
    p.add_argument("--dry-run", action="store_true",
                   help="So imprime o SQL gerado, sem executar.")
    args = p.parse_args()

    if args.mode == "chat":
        missing = [f for f in ("closed_at_col",) if not getattr(args, f)]
        if missing or not args.terminator_filter:
            p.error("modo chat exige --closed-at-col e --terminator-filter.")
        queries = build_chat_sql(
            args.table, args.cid_col, args.closed_at_col,
            args.terminator_filter, args.metric,
        )
    else:  # job
        missing = [n for n in ("start_col", "end_col", "total_col")
                   if not getattr(args, n)]
        if missing:
            p.error("modo job exige --start-col, --end-col e --total-col.")
        queries = build_job_sql(
            args.table, args.cid_col, args.start_col, args.end_col,
            args.total_col, args.terminator_filter, args.metric,
        )

    if args.metric == "all":
        selected = list(queries.keys())
    else:
        if args.metric not in queries:
            p.error(f"metric '{args.metric}' nao disponivel no modo {args.mode}.")
        selected = [args.metric]

    rc = 0
    for name in selected:
        sql = queries[name]
        print("\n" + "=" * 70)
        print(f"-- metric: {name}")
        print("=" * 70)
        print(sql)
        if not args.dry_run:
            if not args.profile:
                p.error("--profile e obrigatorio quando nao se usa --dry-run.")
            rc = run_query(sql, args.profile) or rc
    return rc


if __name__ == "__main__":
    sys.exit(main())
