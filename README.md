# Alfabetização no Brasil: pipeline de dados

Tech Challenge Fase 2, POSTECH FIAP.

| Integrante | RM |
|---|---|
| Gustavo Mainchein | RM377234 |
| Gustavo Lopes | RM377947 |
| Gustavo Valentim | RM377956 |
| Luana Barbosa | RM377490 |

Vídeo executivo: pendente de inclusão pelo grupo.

## Estado da Silver — código 2.0.6, última execução GCP 2.0.4

A versão de código entregue nesta pasta é **2.0.6**. A última execução real comprovada no BigQuery é a **2.0.4**, em 29/12/2026, execução `20261229T205441-dceb55`.

| Evidência | Resultado |
|---|---|
| Execução GCP 2.0.4 | Concluída; 13/13 SQLs executados |
| Qualidade executada na 2.0.4 | 94 verificações; 3 informativas fora da faixa; nenhuma bloqueante reprovada |
| `metas_long` | 37.660 linhas; zero duplicidades |
| `indicadores_integrados` | 36.499 linhas; zero duplicidades |
| Correspondência resultado x meta municipal | 100% entre linhas cobertas |
| Cobertura da fonte municipal | 97,616%; 261 resultados sem meta preservados como `sem_meta` |
| Testes locais do código 2.0.6 | 62 aprovados |
| SQLs de transformação | Os 13 arquivos são idênticos aos executados na 2.0.4 |

O log real da 2.0.4 está em `evidencias/silver_2.0.4_gcp.log`. O resumo está em `evidencias/silver_2.0.4_execucao.md`.

A 2.0.6 ainda **não foi executada novamente no BigQuery**. Ela mantém intactas as 13 transformações da 2.0.4, acrescenta as verificações da 2.0.5, classifica peso amostral não positivo como bloqueante, torna configurável o limite de cobertura municipal, registra métricas de linhas por metadados, corrige a referência da tabela de eventos nas evidências de qualidade e preserva backups quando uma restauração falha. A confirmação dos novos controles no ambiente GCP exige uma execução da 2.0.6. Os números de produção acima pertencem à 2.0.4, não devem ser atribuídos à 2.0.6.

## Contexto

Usamos o dataset `br_inep_avaliacao_alfabetizacao` da [Base dos Dados](https://basedosdados.org/dataset/073a39d4-89cf-4068-b1e8-34ed0d9c0b72). O projeto utiliza o ponto de corte de 743 pontos na escala Saeb para o indicador de alfabetização. As metas pactuadas cobrem 2024 a 2030; a aspiração de universalização é tratada separadamente.

## Fluxo da Silver

```mermaid
flowchart TD
  A[Bronze: tabelas externas e eventos] --> B[silver_work: limpeza e padronização]
  B --> C[metas_long]
  B --> D[perfil geográfico e recálculo ponderado dos microdados]
  C --> E[indicadores_integrados]
  D --> E
  E --> F{Quality Gate: ops.dq_results}
  F -->|aprovado| G[publicação em silver]
  F -->|reprovado| H[nenhuma publicação]
```

As 13 tabelas publicadas pela execução 2.0.4 foram: `alunos`, `municipio`, `uf`, `meta_alfabetizacao_brasil`, `meta_alfabetizacao_uf`, `meta_alfabetizacao_municipio`, `dicionario`, `perfil_alunos_geografia`, `metas_long`, `indicadores_integrados`, `indicador_microdados_municipio`, `validacao_microdados` e `eventos_stream_deduplicados`.

Depois da validação, as tabelas de trabalho são copiadas para `silver`. Os dados brutos permanecem na Bronze. A publicação possui cópias de segurança temporárias e tentativa de restauração se uma cópia final falhar.

## Decisões de tratamento

- As tabelas de metas não possuem a coluna `serie`; a Silver aplica o escopo do desafio (`serie = 2`) e sinaliza a série assumida.
- Meta ausente é classificada como `sem_meta`; nunca é convertida em zero nem interpretada como resultado abaixo da meta.
- Para cada ano-alvo é selecionada a publicação mais recente disponível da meta. Em `metas_long`, é preservado o grão usado na execução aprovada: uma linha por nível geográfico, território, ano, série, rede e tabela de origem.
- A associação de redes respeita o significado das categorias. Uma meta municipal não é associada a resultado de rede pública combinada como se fosse exclusivamente municipal.
- O recálculo com microdados usa o corte 743, o peso amostral e a elegibilidade configurada para presença e preenchimento do caderno. O resultado recalculado é comparado ao indicador oficial em tabela própria; não substitui o indicador oficial.
- A normalização de chaves remove espaços, padroniza códigos e preserva os valores de origem necessários para auditoria.

## Qualidade e validação

As regras ficam em `sql/silver/qualidade.sql` e são executadas antes da publicação. A versão 2.0.6 define **135 verificações**: **110 bloqueantes** e **25 informativas**. Quando as tabelas anteriores de `alunos`, `municipio` e `uf` existem, são executadas mais três comparações de volume com a publicação anterior.

O Quality Gate valida volumes, chaves naturais, duplicidades, valores ausentes, faixas de taxas e metas, tradução pelo dicionário, consistência do perfil de microdados, integridade do recálculo e correspondência dos joins. Resultados são gravados em `ops.dq_results`; uma falha bloqueante interrompe a publicação. As regras informativas registram situações esperadas ou limitações da fonte sem bloquear a execução.

Os limites de JOIN configurados são: 98% para resultados x metas municipais/UF/Brasil; 95% para cobertura da fonte de metas municipais; 50% para a associação do perfil de microdados com resultados municipais; e 98% para a correspondência da taxa recalculada com a taxa oficial. Os dois últimos limites foram definidos com margem em relação às medições GCP de 2.0.4 (52,12% e aproximadamente 99,93%). Consulte `docs/qualidade.md` para a definição de cada regra.

A execução 2.0.4 foi concluída sem bloqueio. A versão 2.0.6 mantém as 135 verificações, incluindo a classificação bloqueante para pesos não positivos e o limite municipal configurável, além das salvaguardas de métricas e publicação; ainda precisa ser executada no GCP para confirmar os novos limites com os dados atuais.

## Como executar (PowerShell)

Requer Python 3.12, identidade/credencial autorizada com acesso ao BigQuery e as tabelas Bronze já registradas. O Google Cloud CLI não é obrigatório quando a máquina já fornece ADC ou a equipe disponibiliza uma credencial de serviço aprovada.

```powershell
py -3.12 -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
pip install -e .
Copy-Item .env.example .env   # confira projeto, bucket e limites
# Configure a autenticação pelo método autorizado da organização.
python -m pipeline.run silver
python -m pipeline.run silver --simular-falha   # demonstra bloqueio sem publicar
```

Testes locais: `pip install -r requirements-dev.txt` e `python -m pytest -q` (62 testes aprovados na revisão 2.0.6). Os testes locais não substituem a execução real no BigQuery.

A medição de 1.776.782.660 bytes foi obtida na execução **1.4.2** de 28/12/2026; o log compartilhado da 2.0.4 não registra o total de bytes. Bytes processados não são custo monetário. A estimativa monetária e as premissas estão em `docs/finops.md`.

Antes de usar Terraform, leia `docs/terraform_state.md`. O state não é distribuído no ZIP; recupere o state remoto ou importe os recursos existentes antes de aplicar. O arquivo `infra/terraform/example.tfvars` contém parâmetros de exemplo. Não execute `terraform apply` antes de conferir o state e o plano. A configuração do Terraform define expiração padrão de tabelas `silver_work` após sete dias; ela ainda precisa ser validada com Terraform e aplicada somente após revisão do state.

## Limitações conhecidas

- 628 registros de alunos sem município/escola foram preservados sem preenchimento artificial.
- Na execução 2.0.4, 261 de 10.948 resultados municipais não tinham cobertura correspondente na fonte; foram mantidos como `sem_meta`.
- O recálculo com microdados apresentou diferenças em uma pequena parte dos registros; os valores e critérios estão documentados em `docs/qualidade.md`.
- A demonstração de falha controlada do Quality Gate altera o limite de cobertura para comprovar o bloqueio sem modificar a Bronze.
- Não há notificação externa configurada (`ALERT_WEBHOOK_URL` vazia), agendamento de produção nem alerta gerenciado no Cloud Monitoring nesta entrega.
- O link do vídeo executivo deve ser incluído pelo grupo após a gravação.

## Documentação

[Matriz de requisitos Silver x PDF](docs/requisitos_silver_pdf.md), [Qualidade](docs/qualidade.md), [arquitetura](docs/arquitetura.md), [custos](docs/finops.md), [monitoramento](docs/monitoramento.md), [investigações](docs/investigacoes.md) e [evidências](evidencias/README_SILVER.md).
