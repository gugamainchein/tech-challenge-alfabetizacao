# Monitoramento operacional

## Histórico de execução

`ops.pipeline_runs` recebe registros por etapa, em modo append. O schema inclui:

| Campo | Descrição |
|---|---|
| `run_id` | Identificador da execução |
| `pipeline` / `step` | Comando e etapa |
| `started_at` | Início em UTC |
| `duration_s` | Duração medida pelo processo |
| `status` | `success` ou `failed` |
| `rows_in` / `rows_out` | Contagens quando a etapa consegue medi-las |
| `bytes_processed` | Bytes processados quando retornados pelo BigQuery |
| `latency_ms` | Latência do micro-lote de streaming, quando aplicável |
| `error` | Mensagem de falha, limitada a 1.000 caracteres |

Nas transformações Silver, `rows_in` e `rows_out` são preenchidos usando `num_rows` dos metadados de origem e destino do BigQuery. Essa leitura não executa `COUNT(*)` nem acrescenta bytes processados. Se uma tabela externa não disponibilizar a contagem nos metadados, o campo fica nulo, sem estimativa. Na etapa de qualidade, `rows_out` representa a quantidade de verificações retornadas.

## Qualidade

`ops.dq_results` armazena cada regra, camada, tabela, severidade, valor observado, limites, estado e erro. Os resultados são gravados antes de o Quality Gate lançar a exceção. Se a gravação dos resultados falhar, o relatório local informa que a persistência não foi confirmada.

## Streaming

O produtor gera `produced_at`; o consumidor grava `ingested_at` e calcula `latency_ms` pela diferença entre esses horários. O consumidor grava eventos válidos repetidos na Bronze; a Silver calcula a versão deduplicada por `event_id`. A média de latência do micro-lote é registrada no tracker. O timestamp de produção não é substituído pelo de ingestão.

## Alertas e limites

Quando `ALERT_WEBHOOK_URL` está configurada, o processo envia uma notificação HTTP em caso de falha. Sem webhook, a execução fica registrada em `ops.pipeline_runs`, mas não há notificação externa. O Terraform ainda não cria políticas gerenciadas do Cloud Monitoring nem orquestrador agendado.
