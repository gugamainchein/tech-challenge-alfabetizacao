# FinOps e medições

## Limites de execução

| Variável | Aplicação | Valor padrão |
|---|---|---:|
| `MAX_QUERY_BYTES_BILLED` | Teto por consulta BigQuery | 1.000.000.000 bytes |
| `MAX_BATCH_BYTES_BILLED` | Teto agregado do batch | 2.000.000.000 bytes |
| `MAX_SILVER_BYTES_BILLED` | Teto agregado das fases Silver e Quality Gate | 3.000.000.000 bytes |

O preflight faz dry-run antes das consultas reais. Os jobs recebem `maximum_bytes_billed` e o pipeline recalcula o limite disponível a cada etapa. Em tabelas externas Parquet, o dry-run desta execução subestimou alguns jobs; por isso, as decisões de segurança também consideram os bytes efetivamente processados e os tetos configurados por job e pelo agregado.

O Terraform declara expiração padrão de sete dias para tabelas de `silver_work`. Essa configuração só passa a valer depois de `terraform plan` revisado e `apply` seguro com o state correto; a aplicação ainda não foi comprovada nesta revisão. A publicação copia as tabelas aprovadas para `silver`; antes, cria cópias temporárias dos destinos existentes em `silver_work`. Se uma cópia falhar, tenta restaurar os destinos já substituídos e remove as tabelas novas que não existiam antes. Se alguma restauração também falhar, os backups são preservados em `silver_work` para recuperação manual, sujeitos à expiração padrão de sete dias depois que essa configuração for aplicada. Isso reduz o risco de publicação parcial, mas não substitui backup gerenciado nem transação multi-tabela. A Bronze batch mantém os objetos de execuções anteriores no GCS. O Terraform prevê mudança para Nearline após 90 dias; isso é alteração de classe, não exclusão do histórico.

## Última medição de bytes disponível — Silver 1.4.2 (28/12/2026)

| Medição | Valor | Origem |
|---|---:|---|
| Bytes processados (transformações e qualidade) | 1.776.782.660 | `evidencias/silver_20261228T231036-f724ec.json` |
| Teto agregado configurado | 3.000.000.000 | mesmo relatório |
| Tabelas publicadas | 13 | mesmo relatório |

Na execução controlada `20261228T223507-5393f6`, foram processados 1.224.651.102 bytes antes do Quality Gate e mais 552.127.558 bytes durante as verificações, totalizando 1.776.778.660 bytes (`silver_20261228T223507-5393f6.json`).

O dry-run em tabelas externas subestima os bytes; por isso o controle usa também `maximum_bytes_billed` e o total medido. O log da execução 2.0.4 em 29/12/2026 não inclui o total de bytes processados; não atribuímos a ela a medição de 1.4.2.

## Medições históricas

| Medição | Valor observado | Origem |
|---|---:|---|
| Objetos exportados para Bronze | 427.814.743 bytes (aprox. 408 MiB) | Manifest/log do batch concluído, sete tabelas |
| Microdados `alunos` na Bronze | 403,82 MiB em 17 arquivos Parquet | Manifest/log do batch |
| `silver.clean.alunos` em execução 1.2.0 | 673.159.446 bytes processados | Log do job BigQuery |
| Consulta de validação da chave candidata em `silver_work.alunos` | 225.347.335 bytes estimados | Dry-run BigQuery executado pela equipe |
| Grupo de DQ `alunos` na versão 1.2.0 | 1.531.029.371 bytes estimados | Dry-run do Quality Gate antigo; ultrapassou o teto por job e não foi executado |

## Custo monetário

O custo mensal em reais ou dólares permanece **pendente de consulta ao Billing**. Os bytes processados não permitem, sozinhos, calcular o custo final da conta sem preço aplicável, descontos/franquias, armazenamento médio, operações de GCS e cadência mensal.

| Serviço | Unidade de cobrança | Quantidade medida necessária | Estado |
|---|---|---|---|
| BigQuery on-demand | Bytes/TiB processados | Bytes por execução e frequência mensal | Medição comprovada da Silver 1.4.2; bytes das versões 2.0.4 e 2.0.6 pendentes; frequência de produção pendente |
| BigQuery storage | GiB-mês | Volume médio das tabelas Bronze, Silver e Ops | Pendente |
| Cloud Storage | GiB-mês, classe e operações | Volume por classe e operações de leitura/escrita | Parcial; tamanho inicial da Bronze conhecido |
| Pub/Sub | Volume de dados e operações | Mensagens/bytes por mês e retenção | Pendente para projeção monetária |

A estimativa monetária precisa consultar os preços vigentes e o Billing da própria conta, considerando localização e cadência planejada. Não foi atribuído preço unitário sem essa consulta.

## Recomendações

1. Comparar sempre bytes estimados e reais; dry-run subestimado não deve ser tratado como leitura gratuita.
2. Não aumentar tetos para contornar uma falha sem identificar a consulta responsável.
3. Selecionar apenas as colunas necessárias nas consultas analíticas; manter `SELECT *` apenas onde a cópia raw exigir preservação integral.
4. Manter bucket e BigQuery em localizações compatíveis para evitar incompatibilidade das External Tables.
5. Conferir Billing por serviço e SKU após cada execução completa.
