# Evidências de infraestrutura e streaming

**Projeto GCP:** `tech-challenge-2fase`  
**Bucket:** `tech-challenge-2fase-alfabetizacao-lake`  
**Região dos recursos:** `southamerica-east1`  
**Localização do BigQuery e do bucket:** `US`

Este registro reúne a implantação inicial e uma execução de streaming feitas pela equipe em dezembro de 2026. As capturas são evidências históricas dessas execuções. A execução Silver mais recente documentada é a 2.0.4, registrada em `silver_2.0.4_gcp.log` (run ID `20261229T205441-dceb55`). A versão 1.4.2 permanece como histórico anterior. A falha controlada do Quality Gate está registrada em `silver_20261228T223507-5393f6.json`.

## 1. Infraestrutura

A equipe registrou a criação dos recursos GCP com Terraform, incluindo datasets BigQuery, tabelas operacionais, bucket GCS e recursos Pub/Sub. A última saída de `terraform apply` preservada neste documento foi:

```text
Apply complete! Resources: 1 added, 0 changed, 0 destroyed.
```

O ambiente também inclui os tópicos `alfabetizacao-eventos` e `alfabetizacao-eventos-dlq`, além da assinatura `alfabetizacao-eventos-sub`.

**Captura do bucket:**

![Bucket do Data Lake no Console GCP](Buckets.png)

**Tópicos e assinatura Pub/Sub:**

![Tópicos e assinatura do Pub/Sub](Pubsub.png)

## 2. Permissões

A conta de serviço usada na configuração da equipe recebeu permissões de administração do Cloud Storage e publicação/consumo no Pub/Sub. A chave JSON permaneceu no ambiente local e não deve ser incluída no repositório.

## 3. Execução de streaming registrada

A equipe registrou uma publicação de 10 mensagens e uma execução do consumidor em 25/12/2026:

| Etapa | Identificador | Resultado registrado |
|---|---|---|
| Produtor | `20261225T223018-d89e99` | 10 mensagens publicadas |
| Consumidor | `20261225T223025-2020b9` | Execução concluída sem erro no log preservado |

Consulta usada para inspecionar a Bronze:

```sql
SELECT *
FROM `tech-challenge-2fase.bronze.eventos_stream`
LIMIT 10;
```

A captura mostra nove linhas retornadas pela consulta. O número exibido é o resultado daquela consulta e daquele momento; não deve ser interpretado como contagem total de mensagens publicadas.

![Eventos registrados na Bronze](tech-challenge-2fase.bronze.eventos_stream-1.png)

A tabela de eventos inválidos também foi inspecionada:

![Eventos inválidos na Bronze](tech-challenge-2fase.bronze.eventos_invalidos.png)

## 4. Monitoramento operacional

A equipe consultou `ops.pipeline_runs` para verificar os registros das etapas de produtor e consumidor:

```sql
SELECT *
FROM `tech-challenge-2fase.ops.pipeline_runs`
ORDER BY started_at DESC
LIMIT 5;
```

![Histórico de execuções da pipeline](tech-challenge-2fase.ops.pipeline_runs.png)

## 5. Relação com a Silver 1.4.2

A execução aprovada mais recente `20261228T231036-f724ec` publicou `silver.eventos_stream_deduplicados` entre as 13 tabelas. O relatório registra `streaming_deduplicated=true`; o log correspondente está em `silver_1.4.2_gcp.log`.

As capturas, os IDs de produtor/consumidor e a evidência de eventos inválidos acima são históricos da execução registrada em 25/12/2026. Não representam uma nova execução do produtor/consumidor em 28/12/2026. A execução Silver 1.4.2 comprova o processamento e a publicação da tabela deduplicada, mas não substitui um log detalhado de uma execução de streaming independente.
