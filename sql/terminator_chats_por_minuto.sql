-- =====================================================================================
-- terminator_chats_por_minuto.sql
-- -------------------------------------------------------------------------------------
-- Objetivo: medir a VELOCIDADE de encerramento de chats pelo Terminator.
--   - Total de chats encerrados por rodada.
--   - Duração da rodada (em minutos).
--   - Chats encerrados por minuto (média da rodada).
--   - Média geral de chats/minuto entre todas as rodadas.
--
-- Cada "rodada" do Terminator é identificada por um CID.
--
-- IMPORTANTE — este é um MODELO. Antes de rodar, ajuste os nomes marcados com  <<< ...
-- usando o resultado de scripts/explorar_databricks.sh (discover-schema).
--
-- Placeholders a preencher:
--   <<<CATALOG>>>       catálogo do Unity Catalog (ex.: prod)
--   <<<SCHEMA>>>        schema (ex.: canonica)
--   <<<TABELA>>>        canonica_chat  OU  canonica_jobs (a que contém os encerramentos)
--   <<<COL_CID>>>       coluna com o identificador da rodada (CID)
--   <<<COL_CLOSED_AT>>> coluna de timestamp do encerramento do chat
--   <<<FILTRO_TERMINATOR>>>  condição que identifica encerramento pelo Terminator
--                            (ex.: closed_by = 'terminator'  /  close_reason = 'crisis'
--                                  /  source = 'terminator_script')
-- =====================================================================================

-- Métrica por rodada (CID)
WITH chats_terminator AS (
    SELECT
        `<<<COL_CID>>>`        AS cid,
        `<<<COL_CLOSED_AT>>>`  AS closed_at
    FROM `<<<CATALOG>>>`.`<<<SCHEMA>>>`.`<<<TABELA>>>`
    WHERE <<<FILTRO_TERMINATOR>>>
      -- opcional: recorte de período para uma rodada específica
      -- AND `<<<COL_CLOSED_AT>>>` >= TIMESTAMP '2026-01-01 00:00:00'
),

por_rodada AS (
    SELECT
        cid,
        COUNT(*)                                                   AS chats_encerrados,
        MIN(closed_at)                                             AS inicio_rodada,
        MAX(closed_at)                                             AS fim_rodada,
        (unix_timestamp(MAX(closed_at)) - unix_timestamp(MIN(closed_at))) / 60.0
                                                                   AS duracao_minutos
    FROM chats_terminator
    GROUP BY cid
)

SELECT
    cid,
    chats_encerrados,
    inicio_rodada,
    fim_rodada,
    ROUND(duracao_minutos, 2)                                      AS duracao_minutos,
    -- chats por minuto: protege contra divisão por zero em rodadas instantâneas
    ROUND(chats_encerrados / NULLIF(duracao_minutos, 0), 2)        AS chats_por_minuto
FROM por_rodada
ORDER BY inicio_rodada DESC;


-- =====================================================================================
-- (Opcional) Média geral entre todas as rodadas — rode separadamente se necessário.
-- =====================================================================================
-- WITH chats_terminator AS (
--     SELECT `<<<COL_CID>>>` AS cid, `<<<COL_CLOSED_AT>>>` AS closed_at
--     FROM `<<<CATALOG>>>`.`<<<SCHEMA>>>`.`<<<TABELA>>>`
--     WHERE <<<FILTRO_TERMINATOR>>>
-- ),
-- por_rodada AS (
--     SELECT
--         cid,
--         COUNT(*) AS chats_encerrados,
--         (unix_timestamp(MAX(closed_at)) - unix_timestamp(MIN(closed_at))) / 60.0 AS duracao_minutos
--     FROM chats_terminator
--     GROUP BY cid
-- )
-- SELECT
--     COUNT(*)                                                         AS total_rodadas,
--     SUM(chats_encerrados)                                            AS total_chats_encerrados,
--     ROUND(AVG(chats_encerrados / NULLIF(duracao_minutos, 0)), 2)     AS media_chats_por_minuto_por_rodada,
--     -- taxa global agregada (total de chats / total de minutos)
--     ROUND(SUM(chats_encerrados) / NULLIF(SUM(duracao_minutos), 0), 2) AS taxa_global_chats_por_minuto
-- FROM por_rodada;
