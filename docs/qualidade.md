# Qualidade de dados da Silver

As regras ficam em `sql/silver/qualidade.sql`. O executor substitui os parâmetros, envia as consultas ao BigQuery, calcula o resultado de cada regra e persiste as linhas em `ops.dq_results` antes de decidir sobre a publicação.

- **Bloqueante:** se sair dos limites ou não puder ser executada, a publicação é interrompida.
- **Informativa:** registra uma condição para acompanhamento. Pode aparecer como `FALHOU` no log bruto sem reprovar o Quality Gate.

## Cobertura implementada na versão 2.0.6

O SQL define 135 verificações (110 bloqueantes e 25 informativas). Quando já existe publicação anterior, o executor acrescenta três métricas de volume para `alunos`, `municipio` e `uf`.

| Grupo | O que é verificado | Comportamento |
|---|---|---|
| `alunos` | volume; ano e identificador; duplicidade pela chave ano/município/escola/aluno; série, presença, caderno, proficiência e peso ausentes; peso não positivo; rede sem geografia; geografia incompleta; consistência com corte 743 e elegibilidade | chaves/duplicidade/inconsistência e peso não positivo bloqueiam; ausências esperadas e coerência do corte são informativas |
| Dicionário dos alunos | disponibilidade de tradução e códigos sem tradução para série, rede, presença, preenchimento do caderno e alfabetizado | bloqueante |
| `municipio` e `uf` | volume, cada coluna da chave natural, duplicidade, mapeamento de série/rede, taxa fora de 0–100 e taxa ausente | chaves, duplicidade, mapeamento e faixa bloqueiam; nulos de taxa são informativos até 5% |
| Metas Brasil/UF/município | volume, chaves naturais, duplicidade, taxa fora de 0–100 e taxa ausente | chaves, duplicidade e faixa bloqueiam; taxa ausente é informativa até 5% |
| `dicionario` | volume; nulos em tabela, coluna, código e descrição; duplicidade e código com mais de uma descrição | bloqueante |
| `metas_long` | volume; ano, geografia, série, rede, nível geográfico e origem; duplicidade no grão do resultado; meta fora de 0–100; meta ausente | integridade, duplicidade e faixa bloqueiam; meta ausente é informativa |
| `perfil_alunos_geografia` | volume, chave e grão, peso total positivo e proficiência média finita | bloqueante |
| `indicadores_integrados` | volume, faixa do resultado, duplicidade, ano/série/rede/geografia e presença das chaves municipais/UF; joins de metas e perfil | bloqueante conforme limites abaixo; volumes de diagnóstico são informativos |
| `indicador_microdados_municipio` | volume, chaves, grão, peso total positivo e taxa recalculada entre 0 e 100 | bloqueante |
| `validacao_microdados` | volume, chaves, duplicidade, correspondência com taxa oficial, ausência de taxa oficial e diferenças entre as taxas | chaves/duplicidade/correspondência bloqueiam; diferenças e ausências pequenas são informativas |
| Streaming de origem e deduplicado | volume, ID nulo, duplicidade, origem simulada, timestamps, latência válida e coerência entre latência registrada e diferença dos timestamps | ID, origem, timestamps e latência bloqueiam; duplicidade antes da deduplicação e volumes são informativos; a saída deduplicada exige IDs únicos |
| Publicação anterior | volume novo dividido pelo volume anteriormente publicado para alunos, município e UF | bloqueante se ficar abaixo de 95%; só executa quando a tabela anterior existe |

## Limites de correspondência dos joins

O PDF exige medição da taxa de correspondência dos joins e reprovação abaixo de um limiar definido e justificado. A Silver mede separadamente os relacionamentos relevantes:

| Relacionamento | Métrica | Limite | Severidade | Justificativa |
|---|---|---:|---|---|
| Resultado municipal x meta municipal | `match_resultado_meta_municipio_2024_2030` | 98% | Bloqueante | garante que chaves ano/município/série/rede casem entre as linhas com cobertura da fonte |
| Cobertura municipal da fonte | `cobertura_minima_meta_municipio` | 95% (`quality.coverage_minimum`) | Bloqueante | a fonte não contém meta para todos os 10.948 resultados; o baseline foi 97,616% |
| Resultado UF x meta UF | `match_resultado_meta_uf_2024_2030` | 98% | Bloqueante | exige correspondência dentro das linhas elegíveis de rede/série/período |
| Resultado Brasil x meta Brasil | `match_resultado_meta_brasil_2024_2030` | 98% | Bloqueante | exige correspondência quando há resultado nacional observado no período |
| Resultado municipal x perfil por microdados | `match_resultado_perfil_microdados` | 50% | Bloqueante | o perfil é enriquecimento complementar; baseline real 2.0.4 foi 52,12%, então o piso admite pequena variação sem aceitar perda ampla |
| Recalculado por microdados x resultado oficial | `match_taxa_recalculada_resultado_oficial` | 98% | Bloqueante | baseline de ausência de taxa oficial foi 0,0737%, equivalente a cerca de 99,93% de correspondência |
| Dicionário x códigos das tabelas | `codigo_sem_traducao.*` | zero códigos sem tradução | Bloqueante | impede que código desconhecido seja silenciosamente transformado em categoria válida |

Cobertura e correspondência não são a mesma coisa. Primeiro se identifica se a fonte possui alguma meta para município/rede; esses casos ausentes ficam como `sem_meta`. A taxa de JOIN exata é calculada apenas sobre registros cobertos. Assim, não se confunde ausência de uma meta publicada com erro técnico de chave.

## Resultados GCP comprovados — execução 2.0.4

Execução `20261229T205441-dceb55`, em 29/12/2026:

- 13 de 13 SQLs concluídos.
- 94 verificações executadas: 91 dentro da faixa e três informativas fora da faixa; nenhuma regra bloqueante reprovou.
- `metas_long`: 37.660 linhas, zero duplicidades.
- `indicadores_integrados`: 36.499 linhas, zero duplicidades.
- Correspondência municipal, UF e Brasil: 100% nos respectivos recortes elegíveis.
- Cobertura municipal da fonte: 97,616%; 261 resultados sem meta foram preservados como `sem_meta`.
- A execução terminou com status `concluída` e salvou o relatório local em `evidencias/silver_20261229T205441-dceb55.json` na máquina que executou o pipeline.

As três regras informativas fora da faixa na 2.0.4 foram: 628 chaves geográficas ausentes em `alunos`; 769.525 pesos nulos ou não positivos (a regra antiga agrupava as duas situações, e a 2.0.5 as separa); e 0,329% de metas ausentes em `metas_long`. A regra de peso separa nulos (diagnóstico informativo, limite 20%) de pesos efetivamente não positivos (bloqueante, limite zero). A evidência histórica 1.4.2 registrou zero pesos não positivos, portanto essa classificação mantém o comportamento esperado para o conjunto já medido.

O log GCP fornecido está preservado em `evidencias/silver_2.0.4_gcp.log`. Consulte também `evidencias/silver_2.0.4_execucao.md`.

## Revisão local da 2.0.6

A 2.0.6 mantém os 13 arquivos SQL de transformação byte a byte iguais aos executados no GCP na 2.0.4. A revisão acrescenta diagnósticos e verificações de qualidade; não altera a lógica que produziu as tabelas aprovadas na 2.0.4.

- 135 regras de qualidade no SQL (110 bloqueantes e 25 informativas), mais até três controles de volume da publicação anterior.
- 62 testes locais aprovados e compilação Python concluída.
- As consultas de qualidade são separadas em 16 comandos SQL completos; os parâmetros são renderizados sem marcadores pendentes.
- O tracker grava `rows_in` e `rows_out` a partir dos metadados BigQuery (`num_rows`), sem executar consultas extras de contagem; quando a origem não fornece esse metadado, o campo fica nulo.
- A referência persistida para a verificação de `eventos_stream` aponta para a tabela da Bronze.
- Se uma restauração de publicação falhar, os backups são preservados para recuperação manual.
- Foi verificada a integridade do separador para os 13 SQLs de transformação e para as consultas de qualidade.

**Limite desta evidência:** a 2.0.6 ainda não foi reexecutada no BigQuery. Portanto, as novas verificações e a classificação bloqueante de pesos não positivos precisam ser confirmadas com uma execução da 2.0.6 no projeto.

## Demonstração de falha do Quality Gate

A execução controlada `20261228T223507-5393f6` usou `python -m pipeline.run silver --simular-falha`. O modo de simulação aumenta o limite mínimo de cobertura municipal para 99,9%, sem alterar dados da Bronze. Como a cobertura observada era 97,616%, a regra bloqueante `cobertura_minima_meta_municipio` reprovou. Os resultados foram persistidos e nenhuma tabela foi publicada (`published=false`). Essa evidência comprova que o mecanismo bloqueia a publicação e persiste o resultado antes da exceção; é uma falha controlada por limiar.

## Recálculo pelos microdados

A execução 1.4.2 habilitou o recálculo ponderado com corte 743, peso amostral e critérios de presença/preenchimento do caderno configurados como `1`. A tabela `validacao_microdados` compara os resultados recalculados com a taxa oficial.

Na evidência histórica 1.4.2, 18.977 linhas tinham taxa oficial; 59 (0,31%) diferiam mais de 1 ponto percentual. A causa dessas diferenças não foi investigada; o recálculo é validação comparativa, não substitui o indicador oficial.
