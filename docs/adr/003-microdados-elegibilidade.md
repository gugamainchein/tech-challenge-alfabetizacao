# ADR 003 — Uso dos microdados de alunos

**Status:** perfil descritivo implementado. Recálculo ponderado do indicador habilitado na configuração usada pela execução Silver 1.4.2, após confirmação dos critérios de elegibilidade registrados no projeto.

A Silver utiliza proficiência e peso amostral para compor uma média ponderada descritiva por recorte territorial, ano, série e rede. Essa métrica descritiva não é confundida com a taxa oficial de alfabetização.

Na execução 1.4.2, `microdata_recalculation.enabled=true` e `eligibility_confirmed=true`. A configuração seleciona presença e preenchimento do caderno com os valores `1` (`presence_values: ["1"]` e `booklet_values: ["1"]`). O cálculo aplica o corte de 743 pontos e o peso amostral, produzindo `silver.indicador_microdados_municipio`.

A tabela `silver.validacao_microdados` compara o recálculo com o indicador oficial. O relatório da execução 1.4.2 registra `microdata_weighted_rate_crosscheck=true` e confirma a publicação das duas tabelas. Na comparação documentada, 59 de 18.977 linhas (0,31%) apresentaram diferença superior a 1 ponto percentual; a causa ainda não foi investigada e deve ser tratada como limitação conhecida.

O recálculo é controlado por configuração. Se os critérios de elegibilidade não estiverem confirmados, a pipeline deve interromper a execução em vez de produzir uma taxa com denominador indefinido.
