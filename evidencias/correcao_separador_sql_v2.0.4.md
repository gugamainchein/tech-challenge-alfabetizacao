# Correção do separador SQL — versão 2.0.4

A execução da versão 2.0.3 falhou ao iniciar a transformação de `metas_long`. O separador de comandos reconhecia qualquer ponto e vírgula seguido de quebra de linha, inclusive quando estava dentro de um comentário SQL. Em `08_metas_long.sql`, isso separou a cláusula `QUALIFY` do `SELECT` e o BigQuery recebeu um fragmento inválido.

A versão 2.0.4 faz a separação fora de comentários de linha/bloco e de literais delimitados por aspas, além de remover o ponto e vírgula desnecessário do comentário. Foram adicionados testes de regressão para garantir que `08_metas_long.sql` seja enviado como uma única consulta e que ponto e vírgula em comentários/textos não dividam comandos.

A informação `table_type=EXTERNAL` da tabela `bronze.meta_alfabetizacao_municipio` é esperada no desenho de ingestão e não causou o erro.
