-- Dicionário oficial: diz o que significa cada código (rede, série, presença...).
CREATE OR REPLACE TABLE `{projeto}.{silver_work}.dicionario` AS
SELECT
  LOWER(TRIM(id_tabela)) AS tabela_referencia,
  LOWER(TRIM(nome_coluna)) AS coluna,
  NULLIF(TRIM(chave), '') AS codigo,
  NULLIF(TRIM(valor), '') AS descricao,
  CAST(cobertura_temporal AS STRING) AS cobertura_temporal,
  CURRENT_TIMESTAMP() AS _silver_processed_at,
  '{run_id}' AS _silver_run_id
FROM `{projeto}.{bronze}.dicionario`;
