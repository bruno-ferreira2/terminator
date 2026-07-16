-- =====================================================================
-- 02_throughput_chat_level.sql
-- Objetivo: calcular a VELOCIDADE de encerramento do Terminator
--           (chats por minuto) por RODADA (CID), a partir de uma tabela
--           onde CADA LINHA e um chat encerrado (ex.: canonica_chat).
--
-- Preencha os placeholders (confirmados via 01_discovery.sql):
--   <TABELA>            catalogo.schema.tabela   (ex.: canonica.chat)
--   <COL_CID>           coluna que identifica a rodada (CID / run_id / batch_id)
--   <COL_CLOSED_AT>     timestamp de encerramento do chat
--   <FILTRO_TERMINATOR> condicao que isola chats encerrados pelo Terminator
--                       ex.: closed_by = 'terminator'
--                            close_reason = 'TERMINATOR'
--                            source = 'terminator-script'
--
-- Definicao de "chats por minuto" da rodada:
--   total de chats da rodada / duracao da rodada em minutos,
--   onde duracao = (ultimo encerramento - primeiro encerramento).
-- =====================================================================

WITH terminator_chats AS (
  SELECT
    CAST(<COL_CID> AS STRING) AS cid,
    <COL_CLOSED_AT>           AS closed_at
  FROM <TABELA>
  WHERE <FILTRO_TERMINATOR>
    AND <COL_CLOSED_AT> IS NOT NULL
),

por_rodada AS (
  SELECT
    cid,
    COUNT(*)              AS total_chats,
    MIN(closed_at)        AS inicio_rodada,
    MAX(closed_at)        AS fim_rodada,
    -- duracao da rodada em minutos (fracionaria)
    (unix_timestamp(MAX(closed_at)) - unix_timestamp(MIN(closed_at))) / 60.0
                          AS duracao_min
  FROM terminator_chats
  GROUP BY cid
)

-- ---------------------------------------------------------------------
-- RESULTADO A: uma linha por rodada (CID) com a velocidade de encerramento
-- ---------------------------------------------------------------------
SELECT
  cid,
  total_chats,
  inicio_rodada,
  fim_rodada,
  ROUND(duracao_min, 2)                             AS duracao_min,
  -- chats por minuto (NULLIF evita divisao por zero em rodadas instantaneas)
  ROUND(total_chats / NULLIF(duracao_min, 0), 2)    AS chats_por_minuto,
  -- fallback util quando a rodada dura menos de 1 min: chats por segundo
  ROUND(total_chats / NULLIF(duracao_min * 60, 0), 2) AS chats_por_segundo
FROM por_rodada
ORDER BY inicio_rodada DESC;


-- =====================================================================
-- RESULTADO B: media GERAL entre todas as rodadas
-- Rode este bloco separadamente (repete a CTE para ser autossuficiente).
-- =====================================================================
WITH terminator_chats AS (
  SELECT
    CAST(<COL_CID> AS STRING) AS cid,
    <COL_CLOSED_AT>           AS closed_at
  FROM <TABELA>
  WHERE <FILTRO_TERMINATOR>
    AND <COL_CLOSED_AT> IS NOT NULL
),
por_rodada AS (
  SELECT
    cid,
    COUNT(*) AS total_chats,
    (unix_timestamp(MAX(closed_at)) - unix_timestamp(MIN(closed_at))) / 60.0 AS duracao_min
  FROM terminator_chats
  GROUP BY cid
)
SELECT
  COUNT(*)                                                        AS qtd_rodadas,
  SUM(total_chats)                                                AS total_chats,
  -- media simples das taxas de cada rodada
  ROUND(AVG(total_chats / NULLIF(duracao_min, 0)), 2)             AS media_chats_por_minuto,
  -- taxa agregada (soma dos chats / soma das duracoes) -- ponderada pelo tamanho
  ROUND(SUM(total_chats) / NULLIF(SUM(duracao_min), 0), 2)        AS chats_por_minuto_agregado
FROM por_rodada;


-- =====================================================================
-- RESULTADO C: serie temporal - chats encerrados por MINUTO dentro de cada
-- rodada (bom para grafico de linha / barras da velocidade ao longo do tempo)
-- =====================================================================
SELECT
  CAST(<COL_CID> AS STRING)            AS cid,
  date_trunc('MINUTE', <COL_CLOSED_AT>) AS minuto,
  COUNT(*)                            AS chats_no_minuto
FROM <TABELA>
WHERE <FILTRO_TERMINATOR>
  AND <COL_CLOSED_AT> IS NOT NULL
GROUP BY CAST(<COL_CID> AS STRING), date_trunc('MINUTE', <COL_CLOSED_AT>)
ORDER BY cid, minuto;
