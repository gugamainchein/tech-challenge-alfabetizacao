# Evidências da camada Silver

## Matriz de requisitos

Consulte `docs/requisitos_silver_pdf.md` para o mapeamento da parte Silver do PDF aos arquivos e às evidências do projeto.

## Execução real em GCP — 2.0.4

- `silver_2.0.4_gcp.log`: log integral fornecido da execução `20261229T205441-dceb55` no projeto `tech-challenge-2fase`.
- `silver_2.0.4_execucao.md`: resumo, contagens, regras informativas e estado de publicação.
- Resultado: 13/13 SQLs executados; sem reprovação bloqueante; `metas_long` com 37.660 linhas/zero duplicidades; `indicadores_integrados` com 36.499 linhas/zero duplicidades.

## Revisão da versão de código 2.0.6

- `silver_2.0.6_revisao_local.md`: lista os checks, métricas operacionais, salvaguardas de publicação, testes locais e limitações. A 2.0.6 não foi reexecutada no GCP.
- A 2.0.6 preserva todos os 13 SQLs de transformação da 2.0.4 e mantém o Quality Gate com 135 verificações (110 bloqueantes e 25 informativas), mais até três verificações de volume versus publicação anterior.

## Histórico GCP 1.4.2

- `silver_1.4.2_gcp.log`, `silver_1.4.2_execucao.md` e `silver_20261228T231036-f724ec.json`: execução anterior aprovada, 13 tabelas e 118 verificações.
- `silver_20261228T223507-5393f6.json`: demonstração controlada de bloqueio do Quality Gate; resultados persistidos e nenhuma publicação.

## Histórico adicional

Os demais logs e JSONs registram execuções anteriores 1.3.x e falhas controladas/de custo. Eles devem ser interpretados com a versão e data de cada arquivo; não representam a versão 2.0.6.

## Fixtures de teste

Os JSONs sintéticos foram movidos para `tests/fixtures/` para não serem confundidos com evidências reais de GCP.
