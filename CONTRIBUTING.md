# Desenvolvimento

## Preparar o ambiente

```powershell
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements-dev.txt
.\.venv\Scripts\python.exe -m pip install -e .
```

## Verificações locais

```powershell
.\.venv\Scripts\python.exe -m compileall -q src tests
.\.venv\Scripts\python.exe -m pytest -q
ruff check src tests
```

Atualize os testes quando alterar transformações, regras de qualidade, schemas ou comportamento da ingestão. Mudanças na estrutura ou no significado das tabelas também devem ser refletidas no README e na documentação técnica.

## Execuções em nuvem

Ao validar uma alteração no GCP, registre o comando executado, o identificador do job, os bytes processados, a contagem de linhas e o resultado do Quality Gate. Não use evidência local como prova de execução em nuvem.

## Credenciais e arquivos locais

Não inclua no repositório arquivos `.env`, chaves de service account, tokens, arquivos de estado do Terraform ou variáveis locais com dados de acesso. Use `.env.example` como referência de configuração.
