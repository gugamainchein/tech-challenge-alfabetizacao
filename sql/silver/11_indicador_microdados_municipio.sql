-- Recalcula a taxa a partir dos alunos.
-- Entram presentes (presenca = 1) com caderno preenchido (= 1), ponderados pelo peso.
CREATE OR REPLACE TABLE `{projeto}.{silver_work}.indicador_microdados_municipio`
PARTITION BY RANGE_BUCKET(ano, GENERATE_ARRAY(2000, 2101, 1))
CLUSTER BY id_municipio, serie, rede AS
SELECT
  ano,
  id_municipio,
  serie,
  rede_descricao AS rede,
  100 * SAFE_DIVIDE(SUM(IF(proficiencia >= 743, peso_aluno, 0)), SUM(peso_aluno))
    AS taxa_alfabetizacao_recalculada,
  COUNT(*) AS alunos_avaliados,
  SUM(peso_aluno) AS peso_total_avaliados,
  743.0 AS ponto_corte_proficiencia,
  'presenca_e_caderno_validos_conforme_dicionario' AS regra_denominador
FROM `{projeto}.{silver_work}.alunos`
WHERE presenca = '1' AND preenchimento_caderno = '1'
  AND proficiencia IS NOT NULL AND peso_aluno > 0
  AND ano IS NOT NULL AND id_municipio IS NOT NULL
GROUP BY ano, id_municipio, serie, rede_descricao;
