# SQL da Silver

Um arquivo por tabela. O Python (`src/pipeline/silver.py`) só troca os nomes entre chaves, executa na ordem, valida e publica.

`{projeto}.{bronze}.municipio` vira `tech-challenge-2fase.bronze.municipio`.

| Arquivo | O que faz |
|---|---|
| `01_dicionario.sql` | significado dos códigos |
| `02` a `04` | limpa alunos, município e UF e traduz os códigos |
| `05` a `07` | limpa as três tabelas de metas |
| `08_metas_long.sql` | unifica as metas mantendo uma linha por nível geográfico, território, ano, série, rede e origem |
| `09_perfil_alunos_geografia.sql` | proficiência média por município |
| `10_indicadores_integrados.sql` | resultado ao lado da meta |
| `11` e `12` | recalcula a taxa pelos alunos e compara com a oficial |
| `13_eventos_stream_deduplicados.sql` | um registro por evento |
| `qualidade.sql` | 135 verificações: 110 bloqueantes e 25 informativas (versão 2.0.6) |
| `volume.sql` | compara o volume com a publicação anterior |

Fluxo: tudo é montado em `silver_work`; só é copiado para `silver` se nenhuma regra bloqueante falhar. Os limites de join ficam em `config/pipeline.yaml`.
