# Investigações de dados e operação

## 1. Falha inicial de acesso ao dataset `ops`

- **Registro:** `evidencias/batch.log`, execução de 24/12/2026.
- **O que ocorreu:** a tentativa inicial conseguiu executar parte da exportação, mas falhou ao gravar métricas porque o dataset `ops` ainda não existia.
- **Situação posterior:** a infraestrutura foi corrigida, o batch completo das sete entidades foi executado e as External Tables foram sincronizadas no projeto `tech-challenge-2fase`. A falha antiga é mantida como histórico; ela não representa o estado atual da Bronze.

## 2. Identificadores do dicionário

- **Schema confirmado:** `id_tabela`, `nome_coluna`, `chave`, `cobertura_temporal` e `valor`.
- **Risco:** a coluna `id_tabela` pode armazenar slugs ou identificadores internos. Sem uma relação confirmada, o dicionário não pode ser associado com segurança às tabelas de origem.
- **Decisão:** o código reconhece slugs conhecidos e aceita um mapa explícito em `config/pipeline.yaml` (`dictionary_table_ids`) para IDs observados na fonte. IDs desconhecidos não recebem tradução presumida e são reprovados pelas verificações de cobertura.
- **Evidências:** o log da execução 1.4.2 registrou três valores reconhecidos. O relatório confirma `dictionary_mapping_schema_supported=true`.

## 3. Granularidade das metas e série escolar

- **Evidência:** os schemas de `meta_alfabetizacao_uf` e `meta_alfabetizacao_municipio` não possuem `serie`; a tabela municipal possui `nivel_alfabetizacao`.
- **Decisão:** não adicionar `serie` às tabelas individuais. Em `metas_long`, o escopo `serie='2'` é derivado do foco do desafio e sinalizado por `serie_assumida=TRUE`. `nivel_alfabetizacao` permanece separado.
- **Histórico:** as tabelas de meta guardam um ano de referência e colunas anuais 2024–2030. Ao formar o formato longo, seleciona-se a referência mais recente por ano-alvo e grão.
- **Join:** códigos de rede do resultado são traduzidos pelo dicionário e comparados aos rótulos textuais das metas.

## 4. Elegibilidade e recálculo dos microdados

Na configuração usada pela Silver 1.4.2, `microdata_recalculation.enabled=true` e `eligibility_confirmed=true`. O cálculo aplica o corte 743, peso amostral e os valores configurados `1` para presença e preenchimento do caderno. A execução publicou `indicador_microdados_municipio` e `validacao_microdados`, e o relatório registra `microdata_weighted_rate_crosscheck=true`. A comparação documentada contém 18.977 linhas com taxa oficial, das quais 59 (0,31%) apresentam diferença superior a 1 p.p.; a causa ainda não foi investigada.

## 5. Registros de alunos sem geografia

Na snapshot analisada em `silver_work.alunos`, 628 registros tinham `id_municipio` e `id_escola` nulos simultaneamente. A rede também estava nula. Desses, 510 tinham presença, proficiência e peso válido; 118 eram ausentes, sem proficiência/peso. Os registros foram mantidos sem atribuir município, escola ou rede. O perfil por geografia os exclui porque não há chave territorial confiável.

## 6. Histórico das primeiras execuções Silver

A execução realizada com a versão 1.2.0 completou as transformações de estágio e parou no Quality Gate: o dry-run do grupo `alunos` estimou 1.531.029.371 bytes, acima do limite de 1.000.000.000 por job. A partir da versão 1.3.0, o runner passou a planejar e executar os grupos de qualidade individualmente dentro do orçamento restante. As execuções 1.3.1 e 1.3.2 estão preservadas como histórico e não representam a versão atual.

## 7. Correção da validação de cobertura municipal

A execução inicial de 28/12/2026 identificou 261 resultados municipais sem cobertura de município/rede na tabela Bronze de metas (96 em 2024 e 165 em 2025). Os registros foram preservados na integração como `sem_meta`. A regra passou a separar cobertura da fonte e correspondência exata do JOIN: a ausência de cobertura é contabilizada à parte, enquanto divergências de ano/geografia/série/rede dentro da cobertura continuam sujeitas ao limite de correspondência de 98%.

Na versão 1.4.2, a cobertura observada foi 10.687 de 10.948 resultados (97,616%), acima do mínimo de 95%; entre os resultados elegíveis, o JOIN municipal atingiu 100%. A Bronze e os dados de origem não foram modificados por essa correção.

## 8. Estado comprovado na versão 1.4.2

- Execução aprovada mais recente: `20261228T231036-f724ec`, com 13 tabelas publicadas, 118 verificações registradas e 1.776.782.660 bytes processados. O log e o relatório estão em `evidencias/`.
- Execução aprovada anterior: `20261228T223006-d15d6e`.
- Recálculo ponderado de microdados e comparação com taxa oficial habilitados e publicados.
- Execução controlada reprovada: `20261228T223507-5393f6`; `cobertura_minima_meta_municipio` falhou sob o limiar de simulação, os resultados foram persistidos e `published=false`.
- O log `silver_1.4.2_gcp.log` e o relatório `silver_20261228T231036-f724ec.json` registram a execução mais recente.
