# ADR 001 — Nuvem e forma de acesso à fonte

**Status:** decisão adotada. A última execução GCP compartilhada é a Silver 2.0.4, em 29/12/2026 (`20261229T205441-dceb55`), registrada em `evidencias/silver_2.0.4_gcp.log`. A 1.4.2 permanece como evidência histórica com relatório JSON e medição de bytes.

## Contexto

O Tech Challenge aceita acesso à fonte no BigQuery ou download direto. O grupo mantém GCP para batch, armazenamento e transformações.

## Decisão

Consultar `basedosdados.br_inep_avaliacao_alfabetizacao` via BigQuery, exportar o snapshot Bronze para Parquet Snappy no GCS e expor os Parquets por External Tables no BigQuery. A Silver é processada no BigQuery.

## Justificativa e trade-offs

- A fonte já está publicada no BigQuery; não é necessário transferir o dado bruto para outro provedor.
- O GCS mantém os snapshots históricos por `run_id`.
- External Tables evitam duplicar os objetos Parquet no dataset do BigQuery, mas as consultas sobre eles continuam processando bytes.
- Batch é controlado por dry-run + `maximum_bytes_billed`; Silver tem o mesmo controle individual e agregado.
- Bucket GCS e dataset BigQuery precisam compartilhar a localização para a External Table.
- A execução em uma localização do GCP diferente da fonte pode aumentar latência/custo de transferência em fluxos futuros; as medições devem ser registradas.

## Atualização da fonte

Nova execução batch escreve um novo `run_id`, sem remover objetos anteriores. A sincronização seleciona o último run_id que contém todas as sete entidades e atualiza as referências externas. Se não houver snapshot completo, sincronização falha sem misturar execuções diferentes.

## Evidência de execução

A Silver 2.0.4 foi executada no projeto `tech-challenge-2fase` em 29/12/2026 (`run_id=20261229T205441-dceb55`) e publicou 13 tabelas. O log está em `evidencias/silver_2.0.4_gcp.log`. A medição de 1.776.782.660 bytes pertence à execução histórica 1.4.2, não à 2.0.4. A execução controlada `20261228T223507-5393f6` demonstra a reprovação do Quality Gate, com resultados persistidos e sem publicação.

## Custo

Os bytes processados e os limites de cobrança são registrados em `docs/finops.md`. Custo monetário mensal de GCS, BigQuery e Pub/Sub permanece pendente de conciliação com Billing/SKU e de uma cadência de produção definida; não se infere custo monetário apenas dos bytes processados.
