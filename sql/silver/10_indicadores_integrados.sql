-- Coloca cada resultado oficial ao lado da sua meta.
CREATE OR REPLACE TABLE `{projeto}.{silver_work}.indicadores_integrados`
PARTITION BY RANGE_BUCKET(ano, GENERATE_ARRAY(2000, 2101, 1))
CLUSTER BY nivel_geografico, id_municipio, sigla_uf, rede AS
WITH resultados AS (
  SELECT 'municipio' AS nivel_geografico, ano, id_municipio, CAST(NULL AS STRING) AS sigla_uf,
    serie, UPPER(rede_descricao) AS rede, rede AS rede_codigo,
    CAST(taxa_alfabetizacao AS FLOAT64) AS resultado, 'municipio' AS tabela_resultado
  FROM `{projeto}.{silver_work}.municipio`
  UNION ALL
  SELECT 'uf', ano, CAST(NULL AS STRING), sigla_uf,
    serie, UPPER(rede_descricao), rede,
    CAST(taxa_alfabetizacao AS FLOAT64), 'uf'
  FROM `{projeto}.{silver_work}.uf`
  UNION ALL
  SELECT 'brasil', ano, CAST(NULL AS STRING), CAST(NULL AS STRING),
    '2', rede, CAST(NULL AS STRING),
    CAST(taxa_alfabetizacao AS FLOAT64), 'meta_alfabetizacao_brasil'
  FROM `{projeto}.{silver_work}.meta_alfabetizacao_brasil`
),
juntos AS (
  SELECT
    r.*,
    m.tabela_origem AS tabela_meta,
    m.meta_alfabetizacao,
    m.serie_assumida,
    m.nivel_alfabetizacao
  FROM resultados AS r
  LEFT JOIN `{projeto}.{silver_work}.metas_long` AS m
    ON m.nivel_geografico = r.nivel_geografico
   AND m.ano = r.ano
   AND m.serie = r.serie
   -- o dicionário chama de "PÚBLICA (ESTADUAL E MUNICIPAL)" o que a meta chama de "PÚBLICA"
   AND m.rede = REPLACE(r.rede, ' (ESTADUAL E MUNICIPAL)', '')
   AND IFNULL(m.id_municipio, '') = IFNULL(r.id_municipio, '')
   AND IFNULL(m.sigla_uf, '') = IFNULL(r.sigla_uf, '')
)
SELECT
  j.nivel_geografico, j.ano, j.id_municipio, j.sigla_uf, j.serie, j.rede, j.rede_codigo,
  IF(j.nivel_geografico = 'brasil', TRUE, j.serie_assumida) AS serie_meta_assumida,
  j.nivel_alfabetizacao AS nivel_alfabetizacao_meta,
  j.resultado AS resultado_alfabetizacao,
  j.meta_alfabetizacao,
  CASE
    WHEN j.resultado IS NULL THEN 'sem_resultado'
    WHEN j.meta_alfabetizacao IS NULL THEN 'sem_meta'
    WHEN j.resultado >= j.meta_alfabetizacao THEN 'atingiu'
    ELSE 'nao_atingiu'
  END AS situacao_meta,
  j.tabela_meta IS NOT NULL AS meta_linha_encontrada,
  j.meta_alfabetizacao IS NOT NULL AS meta_encontrada,
  p.proficiencia_media_ponderada_microdados,
  p.registros_microdados_validos,
  p.peso_total_microdados_observado,
  'oficial' AS origem,
  j.tabela_resultado,
  j.tabela_meta
FROM juntos AS j
LEFT JOIN `{projeto}.{silver_work}.perfil_alunos_geografia` AS p
  ON p.id_municipio = j.id_municipio AND p.ano = j.ano
 AND p.serie = j.serie AND p.rede = j.rede_codigo

UNION ALL

-- metas nacionais de anos que ainda não têm resultado
SELECT
  'brasil', m.ano, CAST(NULL AS STRING), CAST(NULL AS STRING), m.serie, m.rede,
  CAST(NULL AS STRING), m.serie_assumida, m.nivel_alfabetizacao,
  CAST(NULL AS FLOAT64), m.meta_alfabetizacao, 'sem_resultado',
  TRUE, m.meta_alfabetizacao IS NOT NULL,
  CAST(NULL AS FLOAT64), CAST(NULL AS INT64), CAST(NULL AS FLOAT64),
  'oficial', CAST(NULL AS STRING), m.tabela_origem
FROM `{projeto}.{silver_work}.metas_long` AS m
LEFT JOIN `{projeto}.{silver_work}.meta_alfabetizacao_brasil` AS r
  ON r.ano = m.ano AND r.rede = m.rede
WHERE m.nivel_geografico = 'brasil' AND r.ano IS NULL;
