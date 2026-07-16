-- =====================================================================
-- 03_throughput_job_level.sql
-- Objetivo: mesma metrica (chats por minuto por rodada/CID), mas para o
--           caso em que os dados estao numa tabela de JOBS/RODADAS
--           (ex.: canonica_jobs), onde CADA LINHA ja e uma rodada do
--           Terminator com inicio, fim e contagem de chats.
--
-- Preencha os placeholders (confirmados via 01_discovery.sql):
--   <TABELA>            catalogo.schema.tabela   (ex.: canonica.jobs)
--   <COL_CID>           coluna que identifica a rodada (CID)
--   <COL_START>         timestamp de inicio da rodada
--   <COL_END>           timestamp de fim da rodada
--   <COL_TOTAL_CHATS>   coluna com a quantidade de chats encerrados na rodada
--   <FILTRO_TERMINATOR> (opcional) condicao que isola rodadas do Terminator
--                       ex.: job_type = 'terminator'  -- remova a linha se
--                       a tabela ja for so do Terminator.
-- =====================================================================

WITH rodadas AS (
  SELECT
    CAST(<COL_CID> AS STRING) AS cid,
    <COL_START>               AS inicio_rodada,
    <COL_END>                 AS fim_rodada,
    <COL_TOTAL_CHATS>         AS total_chats,
    (unix_timestamp(<COL_END>) - unix_timestamp(<COL_START>)) / 60.0 AS duracao_min
  FROM <TABELA>
  WHERE <FILTRO_TERMINATOR>          -- remova esta linha se nao se aplicar
)

-- ---------------------------------------------------------------------
-- RESULTADO A: uma linha por rodada (CID) com a velocidade de encerramento
-- ---------------------------------------------------------------------
SELECT
  cid,
  total_chats,
  inicio_rodada,
  fim_rodada,
  ROUND(duracao_min, 2)                              AS duracao_min,
  ROUND(total_chats / NULLIF(duracao_min, 0), 2)     AS chats_por_minuto,
  ROUND(total_chats / NULLIF(duracao_min * 60, 0), 2) AS chats_por_segundo
FROM rodadas
ORDER BY inicio_rodada DESC;


-- =====================================================================
-- RESULTADO B: media GERAL entre todas as rodadas
-- =====================================================================
WITH rodadas AS (
  SELECT
    CAST(<COL_CID> AS STRING) AS cid,
    <COL_TOTAL_CHATS>         AS total_chats,
    (unix_timestamp(<COL_END>) - unix_timestamp(<COL_START>)) / 60.0 AS duracao_min
  FROM <TABELA>
  WHERE <FILTRO_TERMINATOR>          -- remova esta linha se nao se aplicar
)
SELECT
  COUNT(*)                                                 AS qtd_rodadas,
  SUM(total_chats)                                         AS total_chats,
  ROUND(AVG(total_chats / NULLIF(duracao_min, 0)), 2)      AS media_chats_por_minuto,
  ROUND(SUM(total_chats) / NULLIF(SUM(duracao_min), 0), 2) AS chats_por_minuto_agregado
FROM rodadas;
