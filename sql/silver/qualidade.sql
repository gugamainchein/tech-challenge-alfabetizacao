-- Regras de qualidade. Cada consulta devolve: regra, tabela, severidade, valor, mínimo e máximo.
-- bloqueante: se falhar, nada é publicado. informativa: só registra.

-- alunos: chaves e conteúdo
WITH m AS (
  SELECT
    COUNT(*) AS linhas,
    COUNTIF(ano IS NULL) AS ano_nulo,
    COUNTIF(id_aluno IS NULL OR TRIM(id_aluno) = '') AS id_aluno_nulo,
    COUNTIF(serie IS NULL OR TRIM(serie) = '') AS serie_ausente,
    COUNTIF(presenca IS NULL OR TRIM(presenca) = '') AS presenca_nula,
    COUNTIF(preenchimento_caderno IS NULL OR TRIM(preenchimento_caderno) = '') AS caderno_nulo,
    SAFE_DIVIDE(COUNTIF(peso_aluno IS NULL), COUNT(*)) AS peso_nulo,
    COUNTIF(peso_aluno IS NOT NULL AND (peso_aluno <= 0 OR IS_NAN(peso_aluno) OR IS_INF(peso_aluno))) AS peso_nao_positivo,
    COUNTIF(ano IS NOT NULL AND id_municipio IS NOT NULL AND id_escola IS NOT NULL
      AND id_aluno IS NOT NULL)
      - COUNT(DISTINCT IF(ano IS NOT NULL AND id_municipio IS NOT NULL
        AND id_escola IS NOT NULL AND id_aluno IS NOT NULL,
        TO_JSON_STRING(STRUCT(ano, id_municipio, id_escola, id_aluno)), NULL)) AS duplicadas,
    COUNTIF(rede IS NULL) AS sem_rede,
    COUNTIF(rede IS NULL AND (id_municipio IS NOT NULL OR id_escola IS NOT NULL)) AS sem_rede_com_geografia,
    COUNTIF(id_municipio IS NULL OR id_escola IS NULL) AS sem_geografia,
    COUNTIF((id_municipio IS NULL) != (id_escola IS NULL)) AS geografia_pela_metade,
    SAFE_DIVIDE(COUNTIF(proficiencia IS NULL), COUNT(*)) AS sem_proficiencia,
    COUNTIF(presenca = '1' AND preenchimento_caderno = '1' AND proficiencia IS NOT NULL
      AND (alfabetizado = '1') != (proficiencia >= 743)) AS fora_743,
    COUNTIF(proficiencia IS NOT NULL AND NOT IFNULL(presenca = '1' AND preenchimento_caderno = '1', FALSE)) AS fora_elegibilidade
  FROM `{projeto}.{silver_work}.alunos`
)
SELECT r.* FROM m, UNNEST([
  STRUCT<regra STRING, tabela STRING, severidade STRING, valor FLOAT64, minimo FLOAT64, maximo FLOAT64>('volume_minimo', 'alunos', 'bloqueante', CAST(linhas AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('nulos_chave.ano', 'alunos', 'bloqueante', CAST(ano_nulo AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_chave.id_aluno', 'alunos', 'bloqueante', CAST(id_aluno_nulo AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('serie_ausente', 'alunos', 'informativa', CAST(serie_ausente AS FLOAT64), CAST(NULL AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('nulos.presenca', 'alunos', 'informativa', CAST(presenca_nula AS FLOAT64), CAST(NULL AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('nulos.preenchimento_caderno', 'alunos', 'informativa', CAST(caderno_nulo AS FLOAT64), CAST(NULL AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('nulos.peso_aluno', 'alunos', 'informativa', CAST(peso_nulo AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0.2 AS FLOAT64)),
  STRUCT('duplicidade', 'alunos', 'bloqueante', CAST(duplicadas AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('rede_ausente', 'alunos', 'informativa', CAST(sem_rede AS FLOAT64), CAST(NULL AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('rede_ausente_com_geografia', 'alunos', 'bloqueante', CAST(sem_rede_com_geografia AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('chaves_geograficas_ausentes', 'alunos', 'informativa', CAST(sem_geografia AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('chaves_geograficas_inconsistentes', 'alunos', 'bloqueante', CAST(geografia_pela_metade AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_proficiencia', 'alunos', 'informativa', CAST(sem_proficiencia AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0.2 AS FLOAT64)),
  STRUCT('peso_amostral_nao_positivo', 'alunos', 'bloqueante', CAST(peso_nao_positivo AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('alfabetizado_incoerente_com_corte_743', 'alunos', 'informativa', CAST(fora_743 AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('proficiencia_fora_da_elegibilidade', 'alunos', 'informativa', CAST(fora_elegibilidade AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64))
]) AS r;

-- alunos: todo código tem tradução
WITH m AS (
  SELECT
    COUNTIF(serie_descricao IS NOT NULL) AS com_serie,
    COUNTIF(serie IS NOT NULL AND serie_descricao IS NULL) AS sem_serie,
    COUNTIF(rede_descricao IS NOT NULL) AS com_rede,
    COUNTIF(rede IS NOT NULL AND rede_descricao IS NULL) AS sem_rede,
    COUNTIF(presenca_descricao IS NOT NULL) AS com_presenca,
    COUNTIF(presenca IS NOT NULL AND presenca_descricao IS NULL) AS sem_presenca,
    COUNTIF(preenchimento_caderno_descricao IS NOT NULL) AS com_preenchimento_caderno,
    COUNTIF(preenchimento_caderno IS NOT NULL AND preenchimento_caderno_descricao IS NULL) AS sem_preenchimento_caderno,
    COUNTIF(alfabetizado_descricao IS NOT NULL) AS com_alfabetizado,
    COUNTIF(alfabetizado IS NOT NULL AND alfabetizado_descricao IS NULL) AS sem_alfabetizado
  FROM `{projeto}.{silver_work}.alunos`
)
SELECT r.* FROM m, UNNEST([
  STRUCT<regra STRING, tabela STRING, severidade STRING, valor FLOAT64, minimo FLOAT64, maximo FLOAT64>('dicionario_mapeamento_disponivel.serie', 'alunos', 'bloqueante', CAST(com_serie AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('codigo_sem_traducao.serie', 'alunos', 'bloqueante', CAST(sem_serie AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('dicionario_mapeamento_disponivel.rede', 'alunos', 'bloqueante', CAST(com_rede AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('codigo_sem_traducao.rede', 'alunos', 'bloqueante', CAST(sem_rede AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('dicionario_mapeamento_disponivel.presenca', 'alunos', 'bloqueante', CAST(com_presenca AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('codigo_sem_traducao.presenca', 'alunos', 'bloqueante', CAST(sem_presenca AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('dicionario_mapeamento_disponivel.preenchimento_caderno', 'alunos', 'bloqueante', CAST(com_preenchimento_caderno AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('codigo_sem_traducao.preenchimento_caderno', 'alunos', 'bloqueante', CAST(sem_preenchimento_caderno AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('dicionario_mapeamento_disponivel.alfabetizado', 'alunos', 'bloqueante', CAST(com_alfabetizado AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('codigo_sem_traducao.alfabetizado', 'alunos', 'bloqueante', CAST(sem_alfabetizado AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64))
]) AS r;

-- municipio
WITH m AS (
  SELECT
    COUNT(*) AS linhas,
    COUNTIF(ano IS NULL OR TRIM(CAST(ano AS STRING)) = '') AS nulo_ano,
    COUNTIF(id_municipio IS NULL OR TRIM(CAST(id_municipio AS STRING)) = '') AS nulo_id_municipio,
    COUNTIF(serie IS NULL OR TRIM(CAST(serie AS STRING)) = '') AS nulo_serie,
    COUNTIF(rede IS NULL OR TRIM(CAST(rede AS STRING)) = '') AS nulo_rede,
    COUNT(*) - COUNT(DISTINCT TO_JSON_STRING(STRUCT(ano, id_municipio, serie, rede))) AS duplicadas,
    COUNTIF(serie_descricao IS NOT NULL) AS com_serie,
    COUNTIF(serie IS NOT NULL AND serie_descricao IS NULL) AS sem_serie,
    COUNTIF(rede_descricao IS NOT NULL) AS com_rede,
    COUNTIF(rede IS NOT NULL AND rede_descricao IS NULL) AS sem_rede,
    COUNTIF(taxa_alfabetizacao NOT BETWEEN 0 AND 100) AS taxa_fora,
    SAFE_DIVIDE(COUNTIF(taxa_alfabetizacao IS NULL), COUNT(*)) AS taxa_nula
  FROM `{projeto}.{silver_work}.municipio`
)
SELECT r.* FROM m, UNNEST([
  STRUCT<regra STRING, tabela STRING, severidade STRING, valor FLOAT64, minimo FLOAT64, maximo FLOAT64>('volume_minimo', 'municipio', 'bloqueante', CAST(linhas AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('nulos_chave.ano', 'municipio', 'bloqueante', CAST(nulo_ano AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_chave.id_municipio', 'municipio', 'bloqueante', CAST(nulo_id_municipio AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_chave.serie', 'municipio', 'bloqueante', CAST(nulo_serie AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_chave.rede', 'municipio', 'bloqueante', CAST(nulo_rede AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('duplicidade', 'municipio', 'bloqueante', CAST(duplicadas AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('dicionario_mapeamento_disponivel.serie', 'municipio', 'bloqueante', CAST(com_serie AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('codigo_sem_traducao.serie', 'municipio', 'bloqueante', CAST(sem_serie AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('dicionario_mapeamento_disponivel.rede', 'municipio', 'bloqueante', CAST(com_rede AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('codigo_sem_traducao.rede', 'municipio', 'bloqueante', CAST(sem_rede AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('taxa_fora_0_100', 'municipio', 'bloqueante', CAST(taxa_fora AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_taxa', 'municipio', 'informativa', CAST(taxa_nula AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0.05 AS FLOAT64))
]) AS r;

-- uf
WITH m AS (
  SELECT
    COUNT(*) AS linhas,
    COUNTIF(ano IS NULL OR TRIM(CAST(ano AS STRING)) = '') AS nulo_ano,
    COUNTIF(sigla_uf IS NULL OR TRIM(CAST(sigla_uf AS STRING)) = '') AS nulo_sigla_uf,
    COUNTIF(serie IS NULL OR TRIM(CAST(serie AS STRING)) = '') AS nulo_serie,
    COUNTIF(rede IS NULL OR TRIM(CAST(rede AS STRING)) = '') AS nulo_rede,
    COUNT(*) - COUNT(DISTINCT TO_JSON_STRING(STRUCT(ano, sigla_uf, serie, rede))) AS duplicadas,
    COUNTIF(serie_descricao IS NOT NULL) AS com_serie,
    COUNTIF(serie IS NOT NULL AND serie_descricao IS NULL) AS sem_serie,
    COUNTIF(rede_descricao IS NOT NULL) AS com_rede,
    COUNTIF(rede IS NOT NULL AND rede_descricao IS NULL) AS sem_rede,
    COUNTIF(taxa_alfabetizacao NOT BETWEEN 0 AND 100) AS taxa_fora,
    SAFE_DIVIDE(COUNTIF(taxa_alfabetizacao IS NULL), COUNT(*)) AS taxa_nula
  FROM `{projeto}.{silver_work}.uf`
)
SELECT r.* FROM m, UNNEST([
  STRUCT<regra STRING, tabela STRING, severidade STRING, valor FLOAT64, minimo FLOAT64, maximo FLOAT64>('volume_minimo', 'uf', 'bloqueante', CAST(linhas AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('nulos_chave.ano', 'uf', 'bloqueante', CAST(nulo_ano AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_chave.sigla_uf', 'uf', 'bloqueante', CAST(nulo_sigla_uf AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_chave.serie', 'uf', 'bloqueante', CAST(nulo_serie AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_chave.rede', 'uf', 'bloqueante', CAST(nulo_rede AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('duplicidade', 'uf', 'bloqueante', CAST(duplicadas AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('dicionario_mapeamento_disponivel.serie', 'uf', 'bloqueante', CAST(com_serie AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('codigo_sem_traducao.serie', 'uf', 'bloqueante', CAST(sem_serie AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('dicionario_mapeamento_disponivel.rede', 'uf', 'bloqueante', CAST(com_rede AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('codigo_sem_traducao.rede', 'uf', 'bloqueante', CAST(sem_rede AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('taxa_fora_0_100', 'uf', 'bloqueante', CAST(taxa_fora AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_taxa', 'uf', 'informativa', CAST(taxa_nula AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0.05 AS FLOAT64))
]) AS r;

-- meta_alfabetizacao_brasil
WITH m AS (
  SELECT
    COUNT(*) AS linhas,
    COUNTIF(ano IS NULL OR TRIM(CAST(ano AS STRING)) = '') AS nulo_ano,
    COUNTIF(rede IS NULL OR TRIM(CAST(rede AS STRING)) = '') AS nulo_rede,
    COUNT(*) - COUNT(DISTINCT TO_JSON_STRING(STRUCT(ano, rede))) AS duplicadas,
    COUNTIF(taxa_alfabetizacao NOT BETWEEN 0 AND 100) AS taxa_fora,
    SAFE_DIVIDE(COUNTIF(taxa_alfabetizacao IS NULL), COUNT(*)) AS taxa_nula
  FROM `{projeto}.{silver_work}.meta_alfabetizacao_brasil`
)
SELECT r.* FROM m, UNNEST([
  STRUCT<regra STRING, tabela STRING, severidade STRING, valor FLOAT64, minimo FLOAT64, maximo FLOAT64>('volume_minimo', 'meta_alfabetizacao_brasil', 'bloqueante', CAST(linhas AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('nulos_chave.ano', 'meta_alfabetizacao_brasil', 'bloqueante', CAST(nulo_ano AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_chave.rede', 'meta_alfabetizacao_brasil', 'bloqueante', CAST(nulo_rede AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('duplicidade', 'meta_alfabetizacao_brasil', 'bloqueante', CAST(duplicadas AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('taxa_fora_0_100', 'meta_alfabetizacao_brasil', 'bloqueante', CAST(taxa_fora AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_taxa', 'meta_alfabetizacao_brasil', 'informativa', CAST(taxa_nula AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0.05 AS FLOAT64))
]) AS r;

-- meta_alfabetizacao_uf
WITH m AS (
  SELECT
    COUNT(*) AS linhas,
    COUNTIF(ano IS NULL OR TRIM(CAST(ano AS STRING)) = '') AS nulo_ano,
    COUNTIF(sigla_uf IS NULL OR TRIM(CAST(sigla_uf AS STRING)) = '') AS nulo_sigla_uf,
    COUNTIF(rede IS NULL OR TRIM(CAST(rede AS STRING)) = '') AS nulo_rede,
    COUNT(*) - COUNT(DISTINCT TO_JSON_STRING(STRUCT(ano, sigla_uf, rede))) AS duplicadas,
    COUNTIF(taxa_alfabetizacao NOT BETWEEN 0 AND 100) AS taxa_fora,
    SAFE_DIVIDE(COUNTIF(taxa_alfabetizacao IS NULL), COUNT(*)) AS taxa_nula
  FROM `{projeto}.{silver_work}.meta_alfabetizacao_uf`
)
SELECT r.* FROM m, UNNEST([
  STRUCT<regra STRING, tabela STRING, severidade STRING, valor FLOAT64, minimo FLOAT64, maximo FLOAT64>('volume_minimo', 'meta_alfabetizacao_uf', 'bloqueante', CAST(linhas AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('nulos_chave.ano', 'meta_alfabetizacao_uf', 'bloqueante', CAST(nulo_ano AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_chave.sigla_uf', 'meta_alfabetizacao_uf', 'bloqueante', CAST(nulo_sigla_uf AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_chave.rede', 'meta_alfabetizacao_uf', 'bloqueante', CAST(nulo_rede AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('duplicidade', 'meta_alfabetizacao_uf', 'bloqueante', CAST(duplicadas AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('taxa_fora_0_100', 'meta_alfabetizacao_uf', 'bloqueante', CAST(taxa_fora AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_taxa', 'meta_alfabetizacao_uf', 'informativa', CAST(taxa_nula AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0.05 AS FLOAT64))
]) AS r;

-- meta_alfabetizacao_municipio
WITH m AS (
  SELECT
    COUNT(*) AS linhas,
    COUNTIF(ano IS NULL OR TRIM(CAST(ano AS STRING)) = '') AS nulo_ano,
    COUNTIF(id_municipio IS NULL OR TRIM(CAST(id_municipio AS STRING)) = '') AS nulo_id_municipio,
    COUNTIF(rede IS NULL OR TRIM(CAST(rede AS STRING)) = '') AS nulo_rede,
    COUNT(*) - COUNT(DISTINCT TO_JSON_STRING(STRUCT(ano, id_municipio, rede))) AS duplicadas,
    COUNTIF(taxa_alfabetizacao NOT BETWEEN 0 AND 100) AS taxa_fora,
    SAFE_DIVIDE(COUNTIF(taxa_alfabetizacao IS NULL), COUNT(*)) AS taxa_nula
  FROM `{projeto}.{silver_work}.meta_alfabetizacao_municipio`
)
SELECT r.* FROM m, UNNEST([
  STRUCT<regra STRING, tabela STRING, severidade STRING, valor FLOAT64, minimo FLOAT64, maximo FLOAT64>('volume_minimo', 'meta_alfabetizacao_municipio', 'bloqueante', CAST(linhas AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('nulos_chave.ano', 'meta_alfabetizacao_municipio', 'bloqueante', CAST(nulo_ano AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_chave.id_municipio', 'meta_alfabetizacao_municipio', 'bloqueante', CAST(nulo_id_municipio AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_chave.rede', 'meta_alfabetizacao_municipio', 'bloqueante', CAST(nulo_rede AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('duplicidade', 'meta_alfabetizacao_municipio', 'bloqueante', CAST(duplicadas AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('taxa_fora_0_100', 'meta_alfabetizacao_municipio', 'bloqueante', CAST(taxa_fora AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_taxa', 'meta_alfabetizacao_municipio', 'informativa', CAST(taxa_nula AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0.05 AS FLOAT64))
]) AS r;

-- dicionario
WITH m AS (
  SELECT
    COUNT(*) AS linhas,
    COUNTIF(tabela_referencia IS NULL OR TRIM(tabela_referencia) = '') AS tabela_referencia_nula,
    COUNTIF(coluna IS NULL OR TRIM(coluna) = '') AS coluna_nula,
    COUNTIF(codigo IS NULL OR TRIM(codigo) = '') AS codigo_nulo,
    COUNTIF(descricao IS NULL OR TRIM(descricao) = '') AS descricao_nula,
    COUNT(*) - COUNT(DISTINCT TO_JSON_STRING(STRUCT(tabela_referencia, coluna, codigo, cobertura_temporal))) AS duplicadas,
    COUNT(DISTINCT TO_JSON_STRING(STRUCT(tabela_referencia, coluna, codigo, descricao)))
      - COUNT(DISTINCT TO_JSON_STRING(STRUCT(tabela_referencia, coluna, codigo))) AS ambiguos
  FROM `{projeto}.{silver_work}.dicionario`
)
SELECT r.* FROM m, UNNEST([
  STRUCT<regra STRING, tabela STRING, severidade STRING, valor FLOAT64, minimo FLOAT64, maximo FLOAT64>('volume_minimo', 'dicionario', 'bloqueante', CAST(linhas AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('nulos.tabela_referencia', 'dicionario', 'bloqueante', CAST(tabela_referencia_nula AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos.coluna', 'dicionario', 'bloqueante', CAST(coluna_nula AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos.codigo', 'dicionario', 'bloqueante', CAST(codigo_nulo AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos.descricao', 'dicionario', 'bloqueante', CAST(descricao_nula AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('duplicidade', 'dicionario', 'bloqueante', CAST(duplicadas AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('codigo_com_duas_descricoes', 'dicionario', 'bloqueante', CAST(ambiguos AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64))
]) AS r;

-- metas_long
WITH m AS (
  SELECT
    COUNT(*) AS linhas,
    COUNTIF(ano IS NULL OR serie IS NULL OR rede IS NULL OR
      nivel_geografico IS NULL OR nivel_geografico NOT IN ('municipio', 'uf', 'brasil') OR
      (nivel_geografico = 'municipio' AND id_municipio IS NULL) OR
      (nivel_geografico = 'uf' AND sigla_uf IS NULL)) AS sem_chave,
    COUNTIF(serie IS NULL OR TRIM(serie) = '') AS serie_ausente,
    COUNTIF(tabela_origem IS NULL OR TRIM(tabela_origem) = '') AS origem_ausente,
    COUNTIF(nivel_geografico IS NULL OR nivel_geografico NOT IN ('brasil', 'uf', 'municipio')) AS nivel_geografico_invalido,
    COUNT(*) - COUNT(DISTINCT TO_JSON_STRING(STRUCT(nivel_geografico, ano, id_municipio, sigla_uf, serie, rede, tabela_origem))) AS duplicadas,
    COUNTIF(meta_alfabetizacao NOT BETWEEN 0 AND 100) AS fora,
    SAFE_DIVIDE(COUNTIF(meta_alfabetizacao IS NULL), COUNT(*)) AS sem_valor
  FROM `{projeto}.{silver_work}.metas_long`
)
SELECT r.* FROM m, UNNEST([
  STRUCT<regra STRING, tabela STRING, severidade STRING, valor FLOAT64, minimo FLOAT64, maximo FLOAT64>('volume_minimo', 'metas_long', 'bloqueante', CAST(linhas AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('chaves_geograficas_nulas', 'metas_long', 'bloqueante', CAST(sem_chave AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('serie_ausente', 'metas_long', 'bloqueante', CAST(serie_ausente AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('tabela_origem_ausente', 'metas_long', 'bloqueante', CAST(origem_ausente AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nivel_geografico_invalido', 'metas_long', 'bloqueante', CAST(nivel_geografico_invalido AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('duplicidade', 'metas_long', 'bloqueante', CAST(duplicadas AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('meta_fora_0_100', 'metas_long', 'bloqueante', CAST(fora AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('meta_ausente', 'metas_long', 'informativa', CAST(sem_valor AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64))
]) AS r;

-- perfil_alunos_geografia
WITH m AS (
  SELECT
    COUNT(*) AS linhas,
    COUNT(*) - COUNT(DISTINCT TO_JSON_STRING(STRUCT(ano, id_municipio, serie, rede))) AS duplicadas,
    COUNTIF(ano IS NULL OR id_municipio IS NULL OR serie IS NULL OR rede IS NULL) AS chaves_nulas,
    COUNTIF(peso_total_microdados_observado IS NULL OR peso_total_microdados_observado <= 0) AS peso_invalido,
    COUNTIF(proficiencia_media_ponderada_microdados IS NULL
      OR IS_NAN(proficiencia_media_ponderada_microdados)
      OR IS_INF(proficiencia_media_ponderada_microdados)) AS proficiencia_invalida
  FROM `{projeto}.{silver_work}.perfil_alunos_geografia`
)
SELECT r.* FROM m, UNNEST([
  STRUCT<regra STRING, tabela STRING, severidade STRING, valor FLOAT64, minimo FLOAT64, maximo FLOAT64>('volume_minimo', 'perfil_alunos_geografia', 'bloqueante', CAST(linhas AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('duplicidade', 'perfil_alunos_geografia', 'bloqueante', CAST(duplicadas AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('chaves_nulas', 'perfil_alunos_geografia', 'bloqueante', CAST(chaves_nulas AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('peso_total_nao_positivo', 'perfil_alunos_geografia', 'bloqueante', CAST(peso_invalido AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('proficiencia_media_invalida', 'perfil_alunos_geografia', 'bloqueante', CAST(proficiencia_invalida AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64))
]) AS r;

-- integração: conteúdo
WITH m AS (
  SELECT
    COUNT(*) AS linhas,
    COUNTIF(resultado_alfabetizacao NOT BETWEEN 0 AND 100
      OR IS_NAN(resultado_alfabetizacao) OR IS_INF(resultado_alfabetizacao)) AS fora,
    COUNT(*) - COUNT(DISTINCT TO_JSON_STRING(STRUCT(nivel_geografico, ano, id_municipio, sigla_uf, serie, rede, tabela_resultado, tabela_meta))) AS duplicadas,
    COUNTIF(ano IS NULL) AS ano_nulo,
    COUNTIF(serie IS NULL OR TRIM(serie) = '') AS serie_nula,
    COUNTIF(rede IS NULL OR TRIM(rede) = '') AS rede_nula,
    COUNTIF(nivel_geografico IS NULL OR nivel_geografico NOT IN ('municipio', 'uf', 'brasil')) AS nivel_geografico_invalido,
    COUNTIF(nivel_geografico = 'municipio' AND (id_municipio IS NULL OR TRIM(id_municipio) = '')) AS municipio_nulo,
    COUNTIF(nivel_geografico = 'uf' AND (sigla_uf IS NULL OR TRIM(sigla_uf) = '')) AS uf_nula,
    COUNTIF(ano IS NULL OR serie IS NULL OR rede IS NULL OR
      nivel_geografico IS NULL OR nivel_geografico NOT IN ('municipio', 'uf', 'brasil') OR
      (nivel_geografico = 'municipio' AND (id_municipio IS NULL OR TRIM(id_municipio) = '')) OR
      (nivel_geografico = 'uf' AND (sigla_uf IS NULL OR TRIM(sigla_uf) = ''))) AS sem_chave,
    COUNTIF(nivel_geografico = 'municipio' AND resultado_alfabetizacao IS NOT NULL) AS resultados_municipais,
    COUNTIF(nivel_geografico = 'municipio' AND resultado_alfabetizacao IS NOT NULL
      AND proficiencia_media_ponderada_microdados IS NOT NULL) AS resultados_com_perfil,
    SAFE_DIVIDE(
      COUNTIF(nivel_geografico = 'municipio' AND resultado_alfabetizacao IS NOT NULL
        AND proficiencia_media_ponderada_microdados IS NOT NULL),
      COUNTIF(nivel_geografico = 'municipio' AND resultado_alfabetizacao IS NOT NULL)) AS com_perfil
  FROM `{projeto}.{silver_work}.indicadores_integrados`
)
SELECT r.* FROM m, UNNEST([
  STRUCT<regra STRING, tabela STRING, severidade STRING, valor FLOAT64, minimo FLOAT64, maximo FLOAT64>('volume_minimo', 'indicadores_integrados', 'bloqueante', CAST(linhas AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('resultado_fora_0_100', 'indicadores_integrados', 'bloqueante', CAST(fora AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('duplicidade', 'indicadores_integrados', 'bloqueante', CAST(duplicadas AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_chave.ano', 'indicadores_integrados', 'bloqueante', CAST(ano_nulo AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_chave.serie', 'indicadores_integrados', 'bloqueante', CAST(serie_nula AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nulos_chave.rede', 'indicadores_integrados', 'bloqueante', CAST(rede_nula AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('nivel_geografico_invalido', 'indicadores_integrados', 'bloqueante', CAST(nivel_geografico_invalido AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('id_municipio_ausente', 'indicadores_integrados', 'bloqueante', CAST(municipio_nulo AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('sigla_uf_ausente', 'indicadores_integrados', 'bloqueante', CAST(uf_nula AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('chaves_nulas', 'indicadores_integrados', 'bloqueante', CAST(sem_chave AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('volume_resultados_municipais_com_perfil', 'indicadores_integrados', 'informativa', CAST(resultados_municipais AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('volume_resultados_municipais_com_perfil_encontrado', 'indicadores_integrados', 'informativa', CAST(resultados_com_perfil AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('match_resultado_perfil_microdados', 'indicadores_integrados', 'bloqueante', CAST(com_perfil AS FLOAT64), {profile_match_min}, 1.0)
]) AS r;

-- integração: taxa de correspondência dos joins com as metas (anos 2024 a 2030)
WITH metas AS (
  SELECT * FROM `{projeto}.{silver_work}.metas_long`
),
-- resultados que deveriam ter meta: a rede existe na tabela de metas daquele nível
resultados AS (
  SELECT
    i.*,
    REPLACE(i.rede, ' (ESTADUAL E MUNICIPAL)', '') AS rede_meta
  FROM `{projeto}.{silver_work}.indicadores_integrados` AS i
  WHERE i.serie = '2' AND i.resultado_alfabetizacao IS NOT NULL AND i.ano BETWEEN 2024 AND 2030
),
redes_com_meta AS (
  SELECT DISTINCT nivel_geografico, rede FROM metas
),
comparaveis AS (
  SELECT r.*
  FROM resultados AS r
  JOIN redes_com_meta AS n
    ON n.nivel_geografico = r.nivel_geografico AND n.rede = r.rede_meta
),
-- municípios que têm alguma meta cadastrada, em qualquer ano
municipios_com_meta AS (
  SELECT DISTINCT id_municipio, rede FROM metas WHERE nivel_geografico = 'municipio'
),
m AS (
  SELECT
    COUNTIF(c.nivel_geografico = 'municipio') AS mun_total,
    COUNTIF(c.nivel_geografico = 'municipio' AND k.id_municipio IS NOT NULL) AS mun_cobertos,
    COUNTIF(c.nivel_geografico = 'municipio' AND k.id_municipio IS NOT NULL
      AND c.meta_linha_encontrada) AS mun_com_par,
    COUNTIF(c.nivel_geografico = 'uf') AS uf_total,
    COUNTIF(c.nivel_geografico = 'uf' AND c.meta_linha_encontrada) AS uf_com_par,
    COUNTIF(c.nivel_geografico = 'brasil') AS br_total,
    COUNTIF(c.nivel_geografico = 'brasil' AND c.meta_linha_encontrada) AS br_com_par
  FROM comparaveis AS c
  LEFT JOIN municipios_com_meta AS k
    ON k.id_municipio = c.id_municipio AND k.rede = c.rede_meta
)
SELECT r.* FROM m, UNNEST([
  STRUCT<regra STRING, tabela STRING, severidade STRING, valor FLOAT64, minimo FLOAT64, maximo FLOAT64>('match_resultado_meta_municipio_2024_2030', 'indicadores_integrados', 'bloqueante', SAFE_DIVIDE(mun_com_par, mun_cobertos), {join_minimo}, 1.0),
  STRUCT('cobertura_minima_meta_municipio', 'indicadores_integrados', 'bloqueante', SAFE_DIVIDE(mun_cobertos, mun_total), {cobertura_minima}, 1.0),
  STRUCT('volume_resultados_com_cobertura_meta_municipio', 'indicadores_integrados', 'bloqueante', CAST(mun_cobertos AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('cobertura_meta_municipio_ausente', 'indicadores_integrados', 'informativa', CAST(mun_total - mun_cobertos AS FLOAT64), CAST(NULL AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('match_resultado_meta_uf_2024_2030', 'indicadores_integrados', 'bloqueante', SAFE_DIVIDE(uf_com_par, uf_total), {join_minimo}, 1.0),
  -- o Brasil pode não ter resultado no período; nesse caso não há o que medir
  STRUCT('match_resultado_meta_brasil_2024_2030', 'indicadores_integrados', 'bloqueante', IFNULL(SAFE_DIVIDE(br_com_par, br_total), 1.0), {join_minimo}, 1.0)
]) AS r;

-- indicador_microdados_municipio
WITH m AS (
  SELECT
    COUNT(*) AS linhas,
    COUNTIF(ano IS NULL OR id_municipio IS NULL OR serie IS NULL OR rede IS NULL) AS chaves_nulas,
    COUNT(*) - COUNT(DISTINCT TO_JSON_STRING(STRUCT(ano, id_municipio, serie, rede))) AS duplicadas,
    COUNTIF(peso_total_avaliados IS NULL OR peso_total_avaliados <= 0) AS peso_total_invalido,
    COUNTIF(taxa_alfabetizacao_recalculada IS NOT NULL
      AND (taxa_alfabetizacao_recalculada < 0 OR taxa_alfabetizacao_recalculada > 100)) AS fora
  FROM `{projeto}.{silver_work}.indicador_microdados_municipio`
)
SELECT r.* FROM m, UNNEST([
  STRUCT<regra STRING, tabela STRING, severidade STRING, valor FLOAT64, minimo FLOAT64, maximo FLOAT64>('volume_minimo', 'indicador_microdados_municipio', 'bloqueante', CAST(linhas AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('chaves_nulas', 'indicador_microdados_municipio', 'bloqueante', CAST(chaves_nulas AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('duplicidade', 'indicador_microdados_municipio', 'bloqueante', CAST(duplicadas AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('peso_total_nao_positivo', 'indicador_microdados_municipio', 'bloqueante', CAST(peso_total_invalido AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('taxa_microdados_fora_0_100', 'indicador_microdados_municipio', 'bloqueante', CAST(fora AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64))
]) AS r;

-- validacao_microdados
WITH m AS (
  SELECT
    COUNT(*) AS linhas,
    COUNTIF(ano IS NULL OR id_municipio IS NULL OR serie IS NULL OR rede IS NULL) AS chaves_nulas,
    COUNT(*) - COUNT(DISTINCT TO_JSON_STRING(STRUCT(ano, id_municipio, serie, rede))) AS duplicadas,
    SAFE_DIVIDE(COUNTIF(taxa_alfabetizacao_oficial IS NULL), COUNT(*)) AS sem_oficial,
    SAFE_DIVIDE(COUNTIF(taxa_alfabetizacao_oficial IS NOT NULL), COUNT(*)) AS com_oficial,
    AVG(diferenca_pontos_percentuais) AS media,
    SAFE_DIVIDE(COUNTIF(diferenca_pontos_percentuais > 1), COUNT(diferenca_pontos_percentuais)) AS acima
  FROM `{projeto}.{silver_work}.validacao_microdados`
)
SELECT r.* FROM m, UNNEST([
  STRUCT<regra STRING, tabela STRING, severidade STRING, valor FLOAT64, minimo FLOAT64, maximo FLOAT64>('volume_minimo', 'validacao_microdados', 'informativa', CAST(linhas AS FLOAT64), CAST(1 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('chaves_nulas', 'validacao_microdados', 'bloqueante', CAST(chaves_nulas AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('duplicidade', 'validacao_microdados', 'bloqueante', CAST(duplicadas AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('match_taxa_recalculada_resultado_oficial', 'validacao_microdados', 'bloqueante', CAST(com_oficial AS FLOAT64), {microdata_official_match_min}, 1.0),
  STRUCT('sem_taxa_oficial', 'validacao_microdados', 'informativa', CAST(sem_oficial AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0.02 AS FLOAT64)),
  STRUCT('diferenca_media_pp_taxa_recalculada', 'validacao_microdados', 'informativa', CAST(media AS FLOAT64), CAST(NULL AS FLOAT64), CAST(1 AS FLOAT64)),
  STRUCT('proporcao_diferenca_acima_1pp', 'validacao_microdados', 'informativa', CAST(acima AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0.05 AS FLOAT64))
]) AS r;

-- eventos recebidos
WITH m AS (
  SELECT
    COUNT(*) AS linhas,
    COUNTIF(event_id IS NULL OR TRIM(event_id) = '') AS sem_id,
    COUNT(event_id) - COUNT(DISTINCT event_id) AS duplicados,
    COUNTIF(origem IS NULL OR origem != 'simulado') AS oficiais,
    COUNTIF(produced_at IS NULL OR ingested_at IS NULL) AS sem_hora,
    COUNTIF(latency_ms IS NULL OR latency_ms < 0 OR IS_NAN(latency_ms) OR IS_INF(latency_ms)) AS latencia_ruim,
    COUNTIF(produced_at IS NOT NULL AND ingested_at IS NOT NULL AND latency_ms IS NOT NULL
      AND ABS(TIMESTAMP_DIFF(ingested_at, produced_at, MILLISECOND) - latency_ms) > 1) AS latencia_divergente
  FROM `{projeto}.{bronze}.eventos_stream`
)
SELECT r.* FROM m, UNNEST([
  STRUCT<regra STRING, tabela STRING, severidade STRING, valor FLOAT64, minimo FLOAT64, maximo FLOAT64>('volume_informativo', 'eventos_stream', 'informativa', CAST(linhas AS FLOAT64), CAST(0 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('event_id_nulo', 'eventos_stream', 'bloqueante', CAST(sem_id AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('duplicidade', 'eventos_stream', 'informativa', CAST(duplicados AS FLOAT64), CAST(NULL AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('origem_nao_simulada', 'eventos_stream', 'bloqueante', CAST(oficiais AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('timestamp_ausente', 'eventos_stream', 'bloqueante', CAST(sem_hora AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('latencia_invalida', 'eventos_stream', 'bloqueante', CAST(latencia_ruim AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('latencia_divergente', 'eventos_stream', 'bloqueante', CAST(latencia_divergente AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64))
]) AS r;

-- eventos deduplicados
WITH m AS (
  SELECT
    COUNT(*) AS linhas,
    COUNTIF(event_id IS NULL OR TRIM(event_id) = '') AS sem_id,
    COUNT(event_id) - COUNT(DISTINCT event_id) AS duplicados,
    COUNTIF(origem IS NULL OR origem != 'simulado') AS oficiais,
    COUNTIF(produced_at IS NULL OR ingested_at IS NULL) AS sem_hora,
    COUNTIF(latency_ms IS NULL OR latency_ms < 0 OR IS_NAN(latency_ms) OR IS_INF(latency_ms)) AS latencia_ruim,
    COUNTIF(produced_at IS NOT NULL AND ingested_at IS NOT NULL AND latency_ms IS NOT NULL
      AND ABS(TIMESTAMP_DIFF(ingested_at, produced_at, MILLISECOND) - latency_ms) > 1) AS latencia_divergente
  FROM `{projeto}.{silver_work}.eventos_stream_deduplicados`
)
SELECT r.* FROM m, UNNEST([
  STRUCT<regra STRING, tabela STRING, severidade STRING, valor FLOAT64, minimo FLOAT64, maximo FLOAT64>('volume_informativo', 'eventos_stream_deduplicados', 'informativa', CAST(linhas AS FLOAT64), CAST(0 AS FLOAT64), CAST(NULL AS FLOAT64)),
  STRUCT('event_id_nulo', 'eventos_stream_deduplicados', 'bloqueante', CAST(sem_id AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('duplicidade', 'eventos_stream_deduplicados', 'bloqueante', CAST(duplicados AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('origem_nao_simulada', 'eventos_stream_deduplicados', 'bloqueante', CAST(oficiais AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('timestamp_ausente', 'eventos_stream_deduplicados', 'bloqueante', CAST(sem_hora AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('latencia_invalida', 'eventos_stream_deduplicados', 'bloqueante', CAST(latencia_ruim AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64)),
  STRUCT('latencia_divergente', 'eventos_stream_deduplicados', 'bloqueante', CAST(latencia_divergente AS FLOAT64), CAST(NULL AS FLOAT64), CAST(0 AS FLOAT64))
]) AS r;
