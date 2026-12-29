-- Microdados: um registro por aluno.
-- "t.* REPLACE" mantém todas as colunas e troca apenas as que são padronizadas.
CREATE OR REPLACE TABLE `{projeto}.{silver_work}.alunos`
PARTITION BY RANGE_BUCKET(ano, GENERATE_ARRAY(2000, 2101, 1))
CLUSTER BY id_municipio, serie, rede AS
WITH dic AS (
  SELECT coluna, codigo, ANY_VALUE(descricao) AS descricao
  FROM `{projeto}.{silver_work}.dicionario`
  WHERE tabela_referencia = 'alunos'
  GROUP BY coluna, codigo
)
SELECT
  t.* REPLACE (
    SAFE_CAST(t.ano AS INT64) AS ano,
    IF(REGEXP_CONTAINS(TRIM(t.id_municipio), r'^[0-9]{1,7}$'),
       LPAD(TRIM(t.id_municipio), 7, '0'), NULL) AS id_municipio,
    NULLIF(TRIM(t.id_escola), '') AS id_escola,
    NULLIF(TRIM(t.id_aluno), '') AS id_aluno,
    NULLIF(TRIM(t.caderno), '') AS caderno,
    NULLIF(TRIM(t.serie), '') AS serie,
    NULLIF(UPPER(TRIM(t.rede)), '') AS rede,
    NULLIF(TRIM(t.presenca), '') AS presenca,
    NULLIF(TRIM(t.preenchimento_caderno), '') AS preenchimento_caderno,
    NULLIF(TRIM(t.alfabetizado), '') AS alfabetizado
  ),
  d_serie.descricao AS serie_descricao,
  d_rede.descricao AS rede_descricao,
  d_presenca.descricao AS presenca_descricao,
  d_preenchimento_caderno.descricao AS preenchimento_caderno_descricao,
  d_alfabetizado.descricao AS alfabetizado_descricao,
  CURRENT_TIMESTAMP() AS _silver_processed_at,
  '{run_id}' AS _silver_run_id,
  '{versao}' AS _silver_transform_version
FROM `{projeto}.{bronze}.alunos` AS t
LEFT JOIN dic AS d_serie
  ON d_serie.coluna = 'serie' AND d_serie.codigo = TRIM(t.serie)
LEFT JOIN dic AS d_rede
  ON d_rede.coluna = 'rede' AND d_rede.codigo = TRIM(t.rede)
LEFT JOIN dic AS d_presenca
  ON d_presenca.coluna = 'presenca' AND d_presenca.codigo = TRIM(t.presenca)
LEFT JOIN dic AS d_preenchimento_caderno
  ON d_preenchimento_caderno.coluna = 'preenchimento_caderno' AND d_preenchimento_caderno.codigo = TRIM(t.preenchimento_caderno)
LEFT JOIN dic AS d_alfabetizado
  ON d_alfabetizado.coluna = 'alfabetizado' AND d_alfabetizado.codigo = TRIM(t.alfabetizado);
