-- Metas por município.
-- "t.* REPLACE" mantém todas as colunas e troca apenas as que são padronizadas.
CREATE OR REPLACE TABLE `{projeto}.{silver_work}.meta_alfabetizacao_municipio`
PARTITION BY RANGE_BUCKET(ano, GENERATE_ARRAY(2000, 2101, 1))
CLUSTER BY id_municipio, rede AS
SELECT
  t.* REPLACE (
    SAFE_CAST(t.ano AS INT64) AS ano,
    IF(REGEXP_CONTAINS(TRIM(t.id_municipio), r'^[0-9]{1,7}$'),
       LPAD(TRIM(t.id_municipio), 7, '0'), NULL) AS id_municipio,
    NULLIF(UPPER(TRIM(t.rede)), '') AS rede
  ),
  CURRENT_TIMESTAMP() AS _silver_processed_at,
  '{run_id}' AS _silver_run_id,
  '{versao}' AS _silver_transform_version
FROM `{projeto}.{bronze}.meta_alfabetizacao_municipio` AS t;
