# Evidências de Entrega — Infraestrutura GCP & Pipeline de Streaming

**Responsável:** Luana  
**Projeto GCP:** `tech-challenge-2fase`  
**Data da validação:** 18/12/2026  
**Escopo:** Provisionamento da infraestrutura como código (Terraform), configuração de permissões IAM e validação ponta a ponta do pipeline de streaming (`Pub/Sub → consume → BigQuery`).

---

## 1. Resumo Executivo

A infraestrutura do projeto no Google Cloud Platform foi provisionada com sucesso via **Terraform** (11 recursos criados sem erros) e o pipeline de streaming foi validado em execução real, publicando 10 eventos no tópico do Pub/Sub e consumindo os dados para a camada `bronze` no BigQuery.

| Etapa | Status | Detalhes |
| :--- | :---: | :--- |
| Ambiente local (`.venv` e dependências) | Concluído | Dependências Python instaladas e variáveis configuradas |
| Permissões IAM (`sa-pipeline-alfabetizacao`) | Concluído | Papéis `Administrador de armazenamento` (`roles/storage.admin`) e `Editor pub/sub` |
| Infraestrutura Terraform (`apply`) | Concluído | 11 recursos provisionados em `tech-challenge-2fase` |
| Producer (`pipeline.run produce --n 10`) | Concluído | 10 eventos publicados (`20261225T223018-d89e99`) |
| Consumer (`pipeline.run consume`) | Concluído | Execução concluída sem erros (`20261225T223025-2020b9`) |
| Validação no BigQuery | Concluído | Registros confirmados em `bronze.eventos_stream` |

---

## 2. Infraestrutura Provisionada (Terraform)

**Comando executado:**
```cmd
terraform apply -var-file="example.tfvars"
```

**Recursos criados no projeto `tech-challenge-2fase`:**

* **BigQuery Datasets (4):**
  * `bronze`
  * `silver`
  * `gold`
  * `ops`
* **BigQuery Tables (3):**
  * `bronze.eventos_stream`
  * `bronze.eventos_invalidos`
  * `ops.pipeline_runs`
* **Cloud Pub/Sub (3):**
  * Tópico principal: `alfabetizacao-eventos`
  * Tópico DLQ (Dead Letter Queue): `alfabetizacao-eventos-dlq`
  * Assinatura: `alfabetizacao-eventos-sub`
* **Cloud Storage (1):**
  * Bucket do Data Lake: `tech-challenge-2fase-alfabetizacao-lake` (`US`, classe `STANDARD`)

**Trecho do log de conclusão:**
```text
google_storage_bucket.lake: Creating...
google_storage_bucket.lake: Creation complete after 3s [id=tech-challenge-2fase-alfabetizacao-lake]

Apply complete! Resources: 1 added, 0 changed, 0 destroyed.
```

> **[INSERIR PRINT AQUI]**  
> *Arquivo sugerido:* `01_terraform_apply.png`  
> *Descrição:* Saída do terminal confirmando o `Apply complete!`.

---

## 3. Permissões e Governança (IAM)

Foi ajustada a permissão da conta de serviço `sa-pipeline-alfabetizacao@tech-challenge-2fase.iam.gserviceaccount.com` para permitir a criação e leitura de buckets no Cloud Storage (resolvendo erro `403 storage.buckets.create` durante o provisionamento):

* **Papel adicionado:** `Administrador de armazenamento` (`roles/storage.admin`)
* **Papel mantido:** `Editor pub/sub` (`roles/pubsub.editor`)
* **Observação de segurança:** A chave JSON da conta de serviço permanece apenas no ambiente local e **não** deve ser versionada no GitHub.

---

## 4. Execução do Pipeline de Streaming

**Variáveis de ambiente utilizadas:**
```cmd
set GCP_PROJECT_ID=tech-challenge-2fase
set GCP_REGION=southamerica-east1
set BQ_LOCATION=US
set GCS_BUCKET=tech-challenge-2fase-alfabetizacao-lake
set PUBSUB_TOPIC=alfabetizacao-eventos
set PUBSUB_SUBSCRIPTION=alfabetizacao-eventos-sub
set PYTHONPATH=src
```

**Publicação e consumo de eventos:**
```cmd
python -m pipeline.run produce --n 10
python -m pipeline.run consume
```

**Log de execução:**
```text
2026-12-25 19:30:21,804 INFO pipeline.ingestion.stream_producer 10 eventos publicados em projects/tech-challenge-2fase/topics/alfabetizacao-eventos
2026-12-25 19:30:22,310 INFO pipeline execução 20261225T223018-d89e99 concluída

2026-12-25 19:30:29,682 INFO pipeline execução 20261225T223025-2020b9 concluída
```

---

## 5. Evidências no Console GCP

### 5.1. Cloud Storage (Bucket)
> ** c:\Users\Luana\Dropbox\PC\Downloads\tech-challenge-alfabetizacao-main\tech-challenge-alfabetizacao-main\evidencias\Buckets.png**  
> *Arquivo sugerido:* `02_storage_bucket.png`  
> *Descrição:* Bucket `tech-challenge-2fase-alfabetizacao-lake` criado em `US` com classe `STANDARD`.

### 5.2. Cloud Pub/Sub (Tópicos e Inscrição)
> ** c:\Users\Luana\Dropbox\PC\Downloads\tech-challenge-alfabetizacao-main\tech-challenge-alfabetizacao-main\evidencias\Pubsub.png **  
> *Arquivo sugerido:* `03_pubsub_topicos.png`  
> *Descrição:* Tópicos `alfabetizacao-eventos`, `alfabetizacao-eventos-dlq` e inscrição `alfabetizacao-eventos-sub`.

### 5.3. BigQuery — `bronze.eventos_stream`
**Consulta utilizada:**
```sql
SELECT *
FROM `tech-challenge-2fase.bronze.eventos_stream`
LIMIT 10;
```
**Resultado observado:** 9 linhas retornadas contendo `event_id`, `event_type` (`nova_medicao`, `atualizacao_meta`), `produced_at` e `id_municipio`.

> **![alt text](tech-challenge-2fase.bronze.eventos_stream-1.png)**  
> *Arquivo sugerido:* `04_bigquery_eventos_stream.png`  
> *Descrição:* Resultado da consulta na tabela `bronze.eventos_stream`.

### 5.4. BigQuery — `ops.pipeline_runs`
**Consulta utilizada:**
```sql
SELECT *
FROM `tech-challenge-2fase.ops.pipeline_runs`
ORDER BY started_at DESC
LIMIT 5;
```

> ** **  
> *Arquivo sugerido:* `05_bigquery_pipeline_runs.png`  
> *Descrição:* Registro operacional das execuções `produce` e `consume`.

### 5.5. BigQuery — `bronze.eventos_invalidos` (DLQ)
**Consulta utilizada:**
```sql
SELECT *
FROM `tech-challenge-2fase.bronze.eventos_invalidos`
LIMIT 10;
```

> ** c:\Users\Luana\Dropbox\PC\Downloads\tech-challenge-alfabetizacao-main\tech-challenge-alfabetizacao-main\evidencias\tech-challenge-2fase.bronze.eventos_invalidos.png **  
> *Arquivo sugerido:* `06_bigquery_eventos_invalidos.png`  
> *Descrição:* Verificação de eventos inválidos / encaminhados para tratamento.