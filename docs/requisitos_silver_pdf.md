# Matriz de requisitos — parte Silver do Tech Challenge

Esta matriz considera apenas o escopo da camada Silver descrito no PDF da Fase 2. Itens de Bronze, Gold, vídeo executivo e apresentação são responsabilidades do projeto/grupo e não são tratados como entregáveis exclusivos da Silver.

## Requisitos da Silver (PDF, página 6)

| Requisito | Implementação no projeto | Situação |
|---|---|---|
| Limpeza de dados | `sql/silver/02_alunos.sql`, `03_municipio.sql`, `04_uf.sql`, `05_meta_brasil.sql`, `06_meta_uf.sql`, `07_meta_municipio.sql` | Implementado |
| Tratamento de valores ausentes | `NULLIF`, `SAFE_CAST`, preservação de nulos e regras em `sql/silver/qualidade.sql` | Implementado; nulos conhecidos são registrados, não preenchidos artificialmente |
| Padronização de nomes e tipos | `TRIM`, `UPPER`, `LOWER`, `SAFE_CAST`, `LPAD` nos SQLs de tratamento | Implementado |
| Validação de consistência | Regras de faixa 0–100, corte 743, elegibilidade, peso, chaves, duplicidade e integridade de tabelas em `qualidade.sql` | Implementado |
| Normalização de chaves | Normalização de códigos, município, UF, ano, série e rede nos SQLs | Implementado |
| Integração das bases | Dicionário, alunos, município, UF, metas Brasil/UF/município, perfil e recálculo por microdados em `02`, `03`, `04`, `08`, `09`, `10`, `11` e `12` | Implementado |

## Requisitos de qualidade (PDF, páginas 7 e 8)

| Requisito | Onde está | Situação |
|---|---|---|
| Verificação de duplicidade | `sql/silver/qualidade.sql` — grãos das tabelas tratadas e eventos deduplicados | Implementado |
| Detecção de valores ausentes | `qualidade.sql` — chaves, dimensões, dicionário, pesos, proficiência, metas e eventos | Implementado; ausências conhecidas são classificadas como bloqueantes ou informativas |
| Validação de chaves de relacionamento | `qualidade.sql` — chaves naturais e códigos sem tradução | Implementado |
| Consistência entre tabelas | `qualidade.sql` — taxas, metas, perfil geográfico, microdados e dados oficiais | Implementado |
| Taxa de correspondência dos joins | `qualidade.sql` — dicionário, metas municipal/UF/Brasil, perfil e validação com indicador oficial | Implementado nos relacionamentos analíticos; o anti-join nacional da consulta 10 é usado para acrescentar anos-meta sem resultado observado, não como enriquecimento de indicador |
| Classificação bloqueante/informativa | Campo `severidade` nas 135 regras de `qualidade.sql` | Implementado: 110 bloqueantes e 25 informativas |
| Bloqueio antes da publicação | `src/pipeline/silver.py` — avalia bloqueios antes do bloco `publicar` | Implementado |
| Persistência dos resultados | `ops.dq_results`; relatório JSON em `evidencias/`; falhas/etapas em `ops.pipeline_runs` | Implementado |
| Demonstração de falha | `python -m pipeline.run silver --simular-falha`; teste `test_quality_gate_persists_failure_and_stops_before_publication` | Implementado; há evidência GCP histórica da falha controlada 1.4.2, ainda não repetida com 2.0.6 |

## JOINs avaliados

- Os cinco JOINs do dicionário em `02_alunos.sql`, mais os JOINs de série/rede de `03_municipio.sql` e `04_uf.sql`, são verificados por disponibilidade de tradução e contagem de códigos sem tradução. Código não mapeado é bloqueante.
- O JOIN dos resultados com metas em `10_indicadores_integrados.sql` tem métricas separadas para município, UF e Brasil.
- O JOIN com `perfil_alunos_geografia` tem a regra `match_resultado_perfil_microdados`.
- O JOIN do recálculo dos microdados com `municipio` em `12_validacao_microdados.sql` tem a regra `match_taxa_recalculada_resultado_oficial`.
- Limites estão centralizados em `config/pipeline.yaml`: 98% para metas e microdados/oficial, 50% para perfil complementar e 95% para cobertura da fonte municipal. Os valores são documentados em `docs/qualidade.md`.

## Monitoramento/FinOps que afetam a etapa Silver

| Requisito operacional do PDF | Implementação | Limitação externa |
|---|---|---|
| Duração, status, entrada e saída por etapa | `src/pipeline/monitoring/runs.py` e `silver.py`; persistência append em `ops.pipeline_runs` | `rows_in`/`rows_out` usam metadados `num_rows`; se BigQuery não fornecer a contagem, o campo fica nulo em vez de inventar valor |
| Bytes processados e teto de consulta | `Executor` em `silver.py` e variáveis `MAX_QUERY_BYTES_BILLED` / `MAX_SILVER_BYTES_BILLED` | A medição de bytes de 2.0.6 ainda depende da nova execução GCP |
| Latência do streaming | `produced_at`, `ingested_at`, `latency_ms` e checks de divergência em `qualidade.sql` | Produção/consumo de eventos é uma parte integrada do pipeline, fora dos 13 SQLs batch Silver |
| Alerta em falha | `src/pipeline/monitoring/alerts.py` via `ALERT_WEBHOOK_URL` | Endpoint real ainda precisa ser fornecido e testado pelo grupo; sem ele, o erro fica persistido, mas não há notificação externa |
| Retenção de `silver_work` | Terraform define expiração padrão de 7 dias | Requer `terraform validate`/`plan` e aplicação segura com o state existente; ainda não comprovados nesta revisão |

## Evidências e limites da revisão

- Execução real GCP 2.0.4: `evidencias/silver_2.0.4_gcp.log` e `evidencias/silver_2.0.4_execucao.md`.
- Código 2.0.6: 13 SQLs de transformação mantidos byte a byte iguais à execução GCP 2.0.4; Quality Gate com 135 regras; testes e compilação locais documentados em `evidencias/silver_2.0.6_revisao_local.md`.
- A 2.0.6 precisa de uma execução real no BigQuery para confirmar as novas regras, métricas de tracker e publicação. Não se atribuem à 2.0.6 os resultados numéricos obtidos na 2.0.4.
- O SQL e o Python da Silver não podem comprovar, por si só, que o grupo configurou o webhook, aplicou o Terraform ou gravou o vídeo executivo.
