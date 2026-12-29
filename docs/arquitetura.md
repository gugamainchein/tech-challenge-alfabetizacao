# Arquitetura e fluxo de dados

## Estado da implantação

A Bronze possui as sete entidades oficiais e o conjunto de eventos simulados no BigQuery. A última execução Silver comprovada no GCP é a **2.0.4**, em 29/12/2026 (`20261229T205441-dceb55`), com 13 tabelas publicadas. O código nesta entrega é **2.0.6**: mantém os 13 SQLs de transformação idênticos à 2.0.4 e as 135 regras de qualidade revisadas na 2.0.6; a 2.0.6 ainda precisa de nova execução no GCP.

```mermaid
flowchart TD
  BD[(Bronze: sete fontes e eventos)] --> WORK[silver_work: limpeza e padronização]
  WORK --> META[metas_long]
  WORK --> PERFIL[perfil geográfico e recálculo ponderado]
  META --> INT[indicadores_integrados]
  PERFIL --> INT
  INT --> DQ[ops.dq_results / Quality Gate]
  DQ -->|nenhuma falha bloqueante| SILVER[13 tabelas publicadas em silver]
  DQ -->|falha bloqueante| STOP[relatório de falha / sem publicação]
  PUB[Pub/Sub] --> CONS[consumidor em micro-lotes]
  CONS --> EV[bronze.eventos_stream]
  CONS --> BAD[bronze.eventos_invalidos / DLQ]
  EV --> WORK
```

## Entidades e uso na Silver

| Entidade Bronze | Uso na Silver |
|---|---|
| `alunos` | Perfil descritivo de proficiência ponderada por peso amostral e recálculo comparativo; não é apresentado como substituto da taxa oficial. |
| `municipio` | Resultado oficial municipal integrado às metas quando existe cobertura de município/rede. |
| `uf` | Resultado oficial estadual integrado às metas estaduais. |
| `meta_alfabetizacao_brasil` | Metas nacionais organizadas em formato longo e comparadas no nível Brasil, conforme os campos disponíveis na fonte. |
| `meta_alfabetizacao_uf` | Metas estaduais por ano e rede; série do 2º ano assumida e sinalizada. |
| `meta_alfabetizacao_municipio` | Metas municipais por ano e rede; preserva o nível de alfabetização selecionado no grão do resultado. |
| `dicionario` | Tradução oficial de códigos categóricos. |
| `eventos_stream` | Eventos simulados deduplicados por `event_id`, mantendo origem e timestamps. |

## Decisões técnicas

- A Bronze é tratada como camada bruta de entrada e não foi alterada na Silver.
- A limpeza preserva as colunas originais e normaliza códigos municipais para sete dígitos; cada resultado registra execução/versão.
- O dicionário é a referência para traduzir categorias. IDs de tabela desconhecidos exigem mapeamento explícito em `dictionary_table_ids`; não há tradução presumida.
- Como as tabelas de metas por UF e município não trazem `serie`, o pipeline identifica o escopo do desafio com `serie='2'` e `serie_assumida=TRUE`. `nivel_alfabetizacao` não é tratado como série escolar.
- A integração respeita ano, geografia, série e rede. Ausência de cobertura da fonte é registrada como `sem_meta`; não se associa uma rede combinada a uma meta municipal.
- `metas_long` mantém uma linha por território, ano, série, rede e tabela de origem na regra de seleção já comprovada em GCP na 2.0.4.
- Eventos simulados têm origem identificada e permanecem distinguíveis dos resultados oficiais.
- O monitoramento gerenciado do Cloud Monitoring e a orquestração agendada não foram implantados nesta entrega.
