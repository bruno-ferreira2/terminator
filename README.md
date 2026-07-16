# terminator

Análise da velocidade de encerramento de chats pelo Terminator (Databricks).

Métrica central: **chats encerrados por minuto**, por **rodada (CID)**.

- Plano, hipóteses e como rodar: [`docs/analise-terminator.md`](docs/analise-terminator.md)
- Descobrir schema das tabelas canônicas: [`scripts/explorar_databricks.sh`](scripts/explorar_databricks.sh)
- Query da métrica (modelo): [`sql/terminator_chats_por_minuto.sql`](sql/terminator_chats_por_minuto.sql)

> Observação: a extração depende de acesso ao Databricks (profile do CLI ou MCP
> `Databricks-sql`). Veja "Status / bloqueio" em `docs/analise-terminator.md`.
