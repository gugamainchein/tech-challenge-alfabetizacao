-- Streaming: o Pub/Sub pode entregar repetido; fica um registro por event_id.
CREATE OR REPLACE TABLE `{projeto}.{silver_work}.eventos_stream_deduplicados`
PARTITION BY DATE(ingested_at)
CLUSTER BY event_id, id_municipio AS
SELECT *
FROM `{projeto}.{bronze}.eventos_stream`
WHERE TRUE
QUALIFY ROW_NUMBER() OVER (
  PARTITION BY event_id
  ORDER BY ingested_at DESC, produced_at DESC
) = 1;
