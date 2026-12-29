# Migração segura do state Terraform existente

O pacote original recebido continha `infra/terraform/terraform.tfstate` e `terraform.tfstate.backup`. O state principal registra o bucket `lake`, os datasets `bronze`, `silver`, `gold` e `ops`, tópicos/assinatura Pub/Sub e tabelas de streaming/monitoramento. Ele foi gerado pelo Terraform 1.17.3 e pelo provider Google 6.50.0.

**Os arquivos de state não foram incluídos no ZIP atualizado**, pois podem conter identificadores e atributos sensíveis. O state é necessário para o Terraform reconhecer recursos já existentes e evitar tentar recriá-los.

## Antes de executar `terraform plan`

1. Preserve uma cópia segura do state antigo e do backup.
2. Copie o state do projeto antigo para a pasta correspondente do projeto atualizado, localmente:

```powershell
Copy-Item "CAMINHO_DO_PROJETO_ANTIGO\infra\terraform\terraform.tfstate" `
  ".\infra\terraform\terraform.tfstate"
Copy-Item "CAMINHO_DO_PROJETO_ANTIGO\infra\terraform\terraform.tfstate.backup" `
  ".\infra\terraform\terraform.tfstate.backup"
```

3. Configure `terraform.tfvars` com **o mesmo** `project_id`, `bucket_name`, `region` e `bq_location` que correspondem aos recursos registrados no state. `example.tfvars` foi preenchido com os valores observados no state existente (`tech-challenge-2fase`, bucket `tech-challenge-2fase-alfabetizacao-lake`, região `southamerica-east1`, localização BigQuery `US`); confirme-os no Console antes de aplicar.

**Atenção:** o `.env` que veio dentro do RAR original apontava para `tech-challenge-2fase-alfabetizacao` (sem o sufixo `-lake`), enquanto o state Terraform e as evidências identificam `tech-challenge-2fase-alfabetizacao-lake`. O `.env.example` atualizado usa o nome do bucket do state. Não reutilize o valor divergente do `.env` antigo.
4. Execute `terraform state list` e confira que os recursos atuais aparecem.
5. Execute `terraform plan` e revise cuidadosamente o resultado.

A atualização desta versão declara o dataset `silver_work`, a tabela `ops.dq_results`, a ativação de APIs e as permissões IAM do Pub/Sub. No projeto da equipe, `silver_work` foi criado manualmente e `ops.dq_results` foi criado pelo runner durante a primeira tentativa Silver. Antes de aplicar Terraform, confira se esses recursos já aparecem no state. Se existirem no GCP e ainda não estiverem no state, importe-os para os endereços correspondentes, por exemplo:

```powershell
terraform import 'google_bigquery_dataset.layers["silver_work"]' "tech-challenge-2fase/silver_work"
terraform import google_bigquery_table.dq_results "tech-challenge-2fase/ops/dq_results"
```

Faça cada import apenas se o recurso existir e não estiver listado em `terraform state list`. Depois execute `terraform plan` e revise o diff. O plano não deve destruir nem substituir bucket, datasets, tópicos, assinaturas ou tabelas existentes.

**Pare** se o plano mostrar `-/+` ou `-` para bucket, datasets, tópicos ou tabelas existentes. Isso normalmente indica state não copiado, variáveis diferentes ou divergência de localização. Não use `terraform destroy` nem apague o bucket para corrigir state.

Se um recurso já existir no GCP, mas não estiver no state, importe-o para o endereço Terraform correspondente antes de aplicar. Exemplo para a tabela DQ se ela tiver sido criada manualmente:

```powershell
terraform import google_bigquery_table.dq_results "SEU_PROJECT_ID/ops/dq_results"
```

Faça import apenas quando o recurso existir e não estiver listado no state. Depois rode `terraform plan` novamente. Nunca compartilhe nem versione `terraform.tfstate`, `terraform.tfstate.backup`, `.env` ou `terraform.tfvars`.


## Entrega 2.0.6

O ZIP do código não inclui `terraform.tfstate`, `terraform.tfstate.backup`, planos ou arquivos `.tfvars` locais. Esses arquivos podem conter identificadores e dados sensíveis da infraestrutura. Antes de executar `terraform plan` ou `terraform apply`, configure o backend remoto utilizado pela equipe ou recupere o state original de forma segura. Se não houver state recuperável, importe os recursos já existentes; não aplique um state vazio sobre recursos em produção.

O Terraform declara os datasets `bronze`, `silver`, `silver_work`, `gold` e `ops`, além das tabelas operacionais `ops.dq_results` e `ops.pipeline_runs`. Na configuração 2.0.6, `silver_work` recebe expiração padrão de sete dias. Essa alteração ainda precisa de `terraform validate` e `plan` no ambiente da equipe, com state recuperado/importado; não aplique sobre state vazio.
