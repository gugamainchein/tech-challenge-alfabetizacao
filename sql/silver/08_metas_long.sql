-- Junta as três tabelas de metas e passa as colunas 2024..2030 para linhas.
-- As metas não têm série: o indicador é do 2º ano, marcado em serie_assumida.
CREATE OR REPLACE TABLE `{projeto}.{silver_work}.metas_long`
PARTITION BY RANGE_BUCKET(ano, GENERATE_ARRAY(2000, 2101, 1))
CLUSTER BY nivel_geografico, id_municipio, sigla_uf, rede AS
WITH origem AS (
  SELECT
    'brasil' AS nivel_geografico, ano AS ano_referencia,
    CAST(NULL AS STRING) AS id_municipio, CAST(NULL AS STRING) AS sigla_uf, rede,
    CAST(NULL AS INT64) AS nivel_alfabetizacao,
    'meta_alfabetizacao_brasil' AS tabela_origem,
    [
      STRUCT(2024 AS ano, meta_alfabetizacao_2024 AS meta),
      STRUCT(2025 AS ano, meta_alfabetizacao_2025 AS meta),
      STRUCT(2026 AS ano, meta_alfabetizacao_2026 AS meta),
      STRUCT(2027 AS ano, meta_alfabetizacao_2027 AS meta),
      STRUCT(2028 AS ano, meta_alfabetizacao_2028 AS meta),
      STRUCT(2029 AS ano, meta_alfabetizacao_2029 AS meta),
      STRUCT(2030 AS ano, meta_alfabetizacao_2030 AS meta)
    ] AS metas
  FROM `{projeto}.{silver_work}.meta_alfabetizacao_brasil`
  UNION ALL
  SELECT
    'uf' AS nivel_geografico, ano AS ano_referencia,
    CAST(NULL AS STRING) AS id_municipio, sigla_uf AS sigla_uf, rede,
    CAST(NULL AS INT64) AS nivel_alfabetizacao,
    'meta_alfabetizacao_uf' AS tabela_origem,
    [
      STRUCT(2024 AS ano, meta_alfabetizacao_2024 AS meta),
      STRUCT(2025 AS ano, meta_alfabetizacao_2025 AS meta),
      STRUCT(2026 AS ano, meta_alfabetizacao_2026 AS meta),
      STRUCT(2027 AS ano, meta_alfabetizacao_2027 AS meta),
      STRUCT(2028 AS ano, meta_alfabetizacao_2028 AS meta),
      STRUCT(2029 AS ano, meta_alfabetizacao_2029 AS meta),
      STRUCT(2030 AS ano, meta_alfabetizacao_2030 AS meta)
    ] AS metas
  FROM `{projeto}.{silver_work}.meta_alfabetizacao_uf`
  UNION ALL
  SELECT
    'municipio' AS nivel_geografico, ano AS ano_referencia,
    id_municipio AS id_municipio, CAST(NULL AS STRING) AS sigla_uf, rede,
    SAFE_CAST(nivel_alfabetizacao AS INT64) AS nivel_alfabetizacao,
    'meta_alfabetizacao_municipio' AS tabela_origem,
    [
      STRUCT(2024 AS ano, meta_alfabetizacao_2024 AS meta),
      STRUCT(2025 AS ano, meta_alfabetizacao_2025 AS meta),
      STRUCT(2026 AS ano, meta_alfabetizacao_2026 AS meta),
      STRUCT(2027 AS ano, meta_alfabetizacao_2027 AS meta),
      STRUCT(2028 AS ano, meta_alfabetizacao_2028 AS meta),
      STRUCT(2029 AS ano, meta_alfabetizacao_2029 AS meta),
      STRUCT(2030 AS ano, meta_alfabetizacao_2030 AS meta)
    ] AS metas
  FROM `{projeto}.{silver_work}.meta_alfabetizacao_municipio`
)
SELECT
  nivel_geografico,
  m.ano,
  ano_referencia,
  id_municipio,
  sigla_uf,
  '2' AS serie,
  TRUE AS serie_assumida,
  nivel_alfabetizacao,
  rede,
  CAST(m.meta AS FLOAT64) AS meta_alfabetizacao,
  tabela_origem
FROM origem, UNNEST(metas) AS m
WHERE TRUE
-- Mantém uma meta por território/ano/série/rede/origem.
-- O indicador de resultado não é separado por nível de alfabetização
-- por isso selecionamos a faixa mais alta da publicação mais recente.
QUALIFY ROW_NUMBER() OVER (
  PARTITION BY nivel_geografico, m.ano, id_municipio, sigla_uf,
               serie, rede, tabela_origem
  ORDER BY ano_referencia DESC, nivel_alfabetizacao DESC
) = 1;
