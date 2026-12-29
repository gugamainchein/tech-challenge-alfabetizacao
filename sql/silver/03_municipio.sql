-- Resultado oficial por município.
-- "t.* REPLACE" mantém todas as colunas e troca apenas as que são padronizadas.
CREATE OR REPLACE TABLE `{projeto}.{silver_work}.municipio`
PARTITION BY RANGE_BUCKET(ano, GENERATE_ARRAY(2000, 2101, 1))
CLUSTER BY id_municipio, serie, rede AS
WITH dic AS (
  SELECT coluna, codigo, ANY_VALUE(descricao) AS descricao
  FROM `{projeto}.{silver_work}.dicionario`
  WHERE tabela_referencia = 'municipio'
  GROUP BY coluna, codigo
)
SELECT
  t.* REPLACE (
    SAFE_CAST(t.ano AS INT64) AS ano,
    IF(REGEXP_CONTAINS(TRIM(t.id_municipio), r'^[0-9]{1,7}$'),
       LPAD(TRIM(t.id_municipio), 7, '0'), NULL) AS id_municipio,
    NULLIF(TRIM(t.serie), '') AS serie,
    NULLIF(UPPER(TRIM(t.rede)), '') AS rede
  ),
  d_serie.descricao AS serie_descricao,
  d_rede.descricao AS rede_descricao,
  CURRENT_TIMESTAMP() AS _silver_processed_at,
  '{run_id}' AS _silver_run_id,
  '{versao}' AS _silver_transform_version
FROM `{projeto}.{bronze}.municipio` AS t
LEFT JOIN dic AS d_serie
  ON d_serie.coluna = 'serie' AND d_serie.codigo = TRIM(t.serie)
LEFT JOIN dic AS d_rede
  ON d_rede.coluna = 'rede' AND d_rede.codigo = TRIM(t.rede);
