-- Compara a taxa recalculada com a oficial.
CREATE OR REPLACE TABLE `{projeto}.{silver_work}.validacao_microdados`
PARTITION BY RANGE_BUCKET(ano, GENERATE_ARRAY(2000, 2101, 1))
CLUSTER BY id_municipio, serie, rede AS
SELECT
  c.ano,
  c.id_municipio,
  c.serie,
  c.rede,
  c.taxa_alfabetizacao_recalculada,
  o.taxa_alfabetizacao AS taxa_alfabetizacao_oficial,
  ABS(c.taxa_alfabetizacao_recalculada - o.taxa_alfabetizacao) AS diferenca_pontos_percentuais,
  c.alunos_avaliados,
  c.peso_total_avaliados
FROM `{projeto}.{silver_work}.indicador_microdados_municipio` AS c
LEFT JOIN `{projeto}.{silver_work}.municipio` AS o
  ON o.ano = c.ano
 AND o.id_municipio = c.id_municipio
 AND o.serie = c.serie
 AND o.rede_descricao = c.rede;
