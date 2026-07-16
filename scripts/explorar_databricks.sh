#!/usr/bin/env bash
#
# explorar_databricks.sh
# -----------------------
# Ajuda a localizar e inspecionar a tabela que contém os chats encerrados pelo
# Terminator no Databricks. Segundo o levantamento inicial, a informação está em
# uma de duas tabelas canônicas: `canonica_chat` OU `canonica_jobs`.
#
# Este script:
#   1. Confirma o warehouse padrão do workspace.
#   2. Procura tabelas cujo nome contenha "canonica" (chat/jobs) no catálogo/schema informados.
#   3. Descobre o schema (colunas, tipos, amostra de dados) das tabelas candidatas.
#   4. Faz uma amostragem para identificar a coluna que marca "encerrado pelo Terminator"
#      e a coluna de CID (identificador da rodada).
#
# Pré-requisitos:
#   - Databricks CLL >= v0.292.0 instalado (`databricks --version`).
#   - Um profile autenticado (`databricks auth profiles`).
#
# Uso:
#   PROFILE=meu-workspace CATALOG=meu_catalogo SCHEMA=meu_schema ./scripts/explorar_databricks.sh
#
# Todas as variáveis podem ser passadas via ambiente. CATALOG/SCHEMA são opcionais:
# se não informados, o script lista os catálogos/schemas disponíveis para você escolher.

set -euo pipefail

PROFILE="${PROFILE:-}"
CATALOG="${CATALOG:-}"
SCHEMA="${SCHEMA:-}"

if [[ -z "${PROFILE}" ]]; then
  echo "ERRO: defina o profile do Databricks. Ex.: PROFILE=meu-workspace $0" >&2
  echo "Profiles disponíveis:" >&2
  databricks auth profiles || true
  exit 1
fi

db() { databricks --profile "${PROFILE}" "$@"; }
query() { databricks --profile "${PROFILE}" experimental aitools tools query "$1"; }

echo "==> Warehouse padrão"
db experimental aitools tools get-default-warehouse || true

if [[ -z "${CATALOG}" ]]; then
  echo
  echo "==> Catálogos disponíveis (defina CATALOG para continuar):"
  db catalogs list
  exit 0
fi

if [[ -z "${SCHEMA}" ]]; then
  echo
  echo "==> Schemas em ${CATALOG} (defina SCHEMA para continuar):"
  db schemas list "${CATALOG}"
  exit 0
fi

echo
echo "==> Procurando tabelas 'canonica*' em ${CATALOG}.${SCHEMA}"
db tables list "${CATALOG}" "${SCHEMA}" | grep -i "canonica" || \
  echo "(nenhuma tabela com 'canonica' no nome; liste todas com: databricks tables list ${CATALOG} ${SCHEMA} --profile ${PROFILE})"

for TBL in canonica_chat canonica_jobs; do
  FQN="${CATALOG}.${SCHEMA}.${TBL}"
  echo
  echo "======================================================================"
  echo "==> Descobrindo schema de ${FQN}"
  echo "======================================================================"
  db experimental aitools tools discover-schema "${FQN}" || \
    echo "(não foi possível descrever ${FQN} — talvez o nome/loc esteja diferente)"

  echo
  echo "-- Procurando colunas candidatas a 'encerrado pelo Terminator' e 'CID' em ${FQN} --"
  query "DESCRIBE ${FQN}" || true
done

echo
echo "==> Feito. Próximo passo: ajuste sql/terminator_chats_por_minuto.sql com os"
echo "    nomes reais de coluna (flag do Terminator, timestamp de encerramento e CID)."
