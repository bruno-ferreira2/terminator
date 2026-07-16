-- =====================================================================
-- 01_discovery.sql
-- Objetivo: LOCALIZAR onde estao os dados de chats encerrados pelo
--           Terminator dentro do Databricks (Unity Catalog).
--
-- Rode cada bloco separadamente no SQL Editor / Notebook do Databricks
-- ou via CLI (veja o README). Use os resultados para preencher os
-- placeholders <...> dos scripts 02_ e 03_.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1) Encontrar tabelas candidatas ("canonica chat" / "canonica jobs")
--    Percorre TODOS os catalogos aos quais voce tem acesso.
-- ---------------------------------------------------------------------
SELECT table_catalog, table_schema, table_name, table_type
FROM system.information_schema.tables
WHERE lower(table_name) LIKE '%canonic%chat%'
   OR lower(table_name) LIKE '%canonic%job%'
   OR lower(table_name) LIKE '%terminat%'
ORDER BY table_catalog, table_schema, table_name;


-- ---------------------------------------------------------------------
-- 2) Listar as COLUNAS dessas tabelas candidatas
--    (ajuste o filtro de nome se a etapa 1 revelou nomes diferentes)
-- ---------------------------------------------------------------------
SELECT table_catalog, table_schema, table_name,
       ordinal_position, column_name, data_type
FROM system.information_schema.columns
WHERE lower(table_name) LIKE '%canonic%chat%'
   OR lower(table_name) LIKE '%canonic%job%'
   OR lower(table_name) LIKE '%terminat%'
ORDER BY table_catalog, table_schema, table_name, ordinal_position;


-- ---------------------------------------------------------------------
-- 3) Procurar colunas-chave em QUALQUER tabela: identificador de rodada
--    (CID), quem/como encerrou (terminator), e o timestamp de encerramento
--    Isso ajuda a achar o filtro certo e a coluna de CID.
-- ---------------------------------------------------------------------
SELECT table_catalog, table_schema, table_name, column_name, data_type
FROM system.information_schema.columns
WHERE lower(column_name) LIKE '%cid%'
   OR lower(column_name) LIKE '%terminat%'
   OR lower(column_name) LIKE '%encerr%'      -- encerrado / encerramento
   OR lower(column_name) LIKE '%close%'        -- closed / close_reason
   OR lower(column_name) LIKE '%finish%'
   OR lower(column_name) LIKE '%run_id%'
   OR lower(column_name) LIKE '%batch%'
ORDER BY table_catalog, table_schema, table_name, column_name;


-- ---------------------------------------------------------------------
-- 4) Inspecionar a estrutura completa da tabela escolhida
--    Substitua <TABELA> por catalogo.schema.tabela.
--    (Use backticks se o nome tiver hifens: `meu-catalogo`.schema.tabela)
-- ---------------------------------------------------------------------
DESCRIBE TABLE EXTENDED <TABELA>;


-- ---------------------------------------------------------------------
-- 5) Amostra de linhas para entender os valores reais
--    -> Descubra AQUI qual valor marca "encerrado pelo Terminator".
--       Ex.: closed_by = 'terminator', close_reason = 'TERMINATOR',
--            source = 'terminator-script', is_terminator = true, etc.
-- ---------------------------------------------------------------------
SELECT *
FROM <TABELA>
LIMIT 50;


-- ---------------------------------------------------------------------
-- 6) Descobrir os valores distintos da coluna que indica QUEM encerrou
--    Troque <COL_QUEM_ENCERROU> pela coluna candidata da etapa 3/5.
--    Isso confirma exatamente o valor a usar no <FILTRO_TERMINATOR>.
-- ---------------------------------------------------------------------
SELECT <COL_QUEM_ENCERROU> AS valor, COUNT(*) AS qtd
FROM <TABELA>
GROUP BY <COL_QUEM_ENCERROU>
ORDER BY qtd DESC
LIMIT 100;


-- ---------------------------------------------------------------------
-- 7) Confirmar que existem varias rodadas por CID e ver o intervalo de datas
--    Troque <COL_CID>, <COL_CLOSED_AT> e <FILTRO_TERMINATOR>.
-- ---------------------------------------------------------------------
SELECT <COL_CID>                       AS cid,
       COUNT(*)                        AS total_chats,
       MIN(<COL_CLOSED_AT>)            AS primeiro_encerramento,
       MAX(<COL_CLOSED_AT>)            AS ultimo_encerramento
FROM <TABELA>
WHERE <FILTRO_TERMINATOR>
GROUP BY <COL_CID>
ORDER BY ultimo_encerramento DESC
LIMIT 50;
