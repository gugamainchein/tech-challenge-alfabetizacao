-- Carga incompleta: a nova versão não pode ter menos de 95% das linhas já publicadas.
SELECT
  'volume_vs_publicacao_anterior' AS regra,
  '{tabela}' AS tabela,
  'bloqueante' AS severidade,
  SAFE_DIVIDE(
    (SELECT COUNT(*) FROM `{projeto}.{silver_work}.{tabela}`),
    (SELECT COUNT(*) FROM `{projeto}.{silver}.{tabela}`)
  ) AS valor,
  0.95 AS minimo,
  CAST(NULL AS FLOAT64) AS maximo;
