-- Metas por UF.
-- "t.* REPLACE" mantém todas as colunas e troca apenas as que são padronizadas.
CREATE OR REPLACE TABLE `{projeto}.{silver_work}.meta_alfabetizacao_uf`
PARTITION BY RANGE_BUCKET(ano, GENERATE_ARRAY(2000, 2101, 1))
CLUSTER BY sigla_uf, rede AS
SELECT
  t.* REPLACE (
    SAFE_CAST(t.ano AS INT64) AS ano,
    NULLIF(UPPER(TRIM(t.sigla_uf)), '') AS sigla_uf,
    NULLIF(UPPER(TRIM(t.rede)), '') AS rede
  ),
  CURRENT_TIMESTAMP() AS _silver_processed_at,
  '{run_id}' AS _silver_run_id,
  '{versao}' AS _silver_transform_version
FROM `{projeto}.{bronze}.meta_alfabetizacao_uf` AS t;
