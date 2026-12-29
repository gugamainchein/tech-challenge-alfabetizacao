-- Proficiência média ponderada por município (descritivo, não é a taxa oficial).
CREATE OR REPLACE TABLE `{projeto}.{silver_work}.perfil_alunos_geografia`
PARTITION BY RANGE_BUCKET(ano, GENERATE_ARRAY(2000, 2101, 1))
CLUSTER BY nivel_geografico, id_municipio, serie, rede AS
SELECT
  ano,
  'municipio' AS nivel_geografico,
  id_municipio,
  CAST(NULL AS STRING) AS sigla_uf,
  serie,
  rede,
  SAFE_DIVIDE(SUM(proficiencia * peso_aluno), SUM(peso_aluno))
    AS proficiencia_media_ponderada_microdados,
  COUNT(*) AS registros_microdados_validos,
  SUM(peso_aluno) AS peso_total_microdados_observado,
  'somente_proficiencia_observada_e_peso_positivo' AS regra_inclusao
FROM `{projeto}.{silver_work}.alunos`
WHERE ano IS NOT NULL AND id_municipio IS NOT NULL
  AND serie IS NOT NULL AND rede IS NOT NULL
  AND proficiencia IS NOT NULL AND peso_aluno > 0
GROUP BY ano, id_municipio, serie, rede;
