# Roteiro sugerido do vídeo executivo (até 5 minutos)

A execução GCP mais recente compartilhada é a Silver 2.0.4, registrada em `evidencias/silver_2.0.4_gcp.log` (run ID `20261229T205441-dceb55`). A evidência controlada de reprovação do Quality Gate está em `evidencias/silver_20261228T223507-5393f6.json` (versão histórica 1.4.2). A versão de código 2.0.6 ainda aguarda nova execução no GCP. O vídeo executivo continua pendente de gravação e inclusão do link pelo grupo.

Use apenas métricas produzidas por execução real. Não apresente bytes processados como custo efetivo e não afirme que alertas externos ou agendamento estão implantados.

| Tempo | Bloco | Mensagem e evidência visual | Responsável |
|---|---|---|---|
| 0:00–0:40 | Problema | Indicador Criança Alfabetizada, ponto de corte de 743 e necessidade de comparar resultados a metas territoriais. | A definir |
| 0:40–1:30 | Arquitetura | Diagrama Bronze → GCS Parquet → External Tables → Silver → Quality Gate; Pub/Sub para eventos simulados. | A definir |
| 1:30–2:35 | Silver e qualidade | Mostrar padronização de chaves, `metas_long`, `indicadores_integrados`, estados `atingiu`, `nao_atingiu`, `sem_meta` e `sem_resultado`, além de `ops.dq_results`. | A definir |
| 2:35–3:30 | Operação e custo | Mostrar run ID `20261229T205441-dceb55`, os 13 SQLs concluídos, 37.660 linhas em `metas_long`, 36.499 em `indicadores_integrados` e ausência de bloqueio. Se mencionar os 1.776.782.660 bytes, identificar explicitamente como medição da execução 1.4.2, não da 2.0.4. Explicar que bytes não equivalem a custo monetário. | A definir |
| 3:30–4:25 | Uso em IA | Mostrar o perfil geográfico e o recálculo ponderado dos microdados; alertar para vazamento de alvo e para as 59 diferenças acima de 1 p.p. ainda não investigadas. | A definir |
| 4:25–5:00 | Limitações e fechamento | Mostrar a falha controlada `20261228T223507-5393f6`, sem publicação e com resultados persistidos. Mencionar webhook, agendamento e custo mensal como pendências. | A definir |

## Checklist antes de gravar

- Substituir os campos de responsável.
- Usar `evidencias/silver_2.0.4_gcp.log` como evidência da execução 2.0.4; apresentar a 2.0.6 apenas como revisão local até obter novo log GCP.
- Mostrar valores iguais aos registrados no README, `evidencias/` e BigQuery.
- Rotular os eixos de todos os gráficos.
- Não apresentar a falha controlada por limiar como injeção de dado inválido.
- Inserir o link final do vídeo no README.
