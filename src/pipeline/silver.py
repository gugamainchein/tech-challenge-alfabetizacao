"""Camada Silver: executa os SQL de sql/silver, valida e publica."""

import json
import logging
import re
from datetime import datetime, timezone

from pipeline.costs import job_byte_cap
from pipeline.settings import ROOT

log = logging.getLogger(__name__)

VERSAO = "2.0.6"
SQL_DIR = ROOT / "sql" / "silver"
COBERTURA_SIMULADA = 0.999  # acima do real, para demonstrar o bloqueio
_REFERENCIAS_SQL = re.compile(r"\b(?:FROM|JOIN)\s+`([^`]+)`", re.IGNORECASE)
_DESTINO_SQL = re.compile(
    r"\bCREATE\s+OR\s+REPLACE\s+TABLE\s+`([^`]+)`", re.IGNORECASE
)


class QualityGateError(Exception):
    pass


def comandos(sql: str, valores: dict) -> list[str]:
    """Substitui parâmetros e separa SQLs sem cortar comentários ou textos."""
    for nome, valor in valores.items():
        sql = sql.replace("{" + nome + "}", str(valor))

    partes: list[str] = []
    atual: list[str] = []
    estado = "normal"
    quote = ""
    i = 0

    while i < len(sql):
        char = sql[i]
        seguinte = sql[i + 1] if i + 1 < len(sql) else ""

        if estado == "comentario_linha":
            atual.append(char)
            if char == "\n":
                estado = "normal"
            i += 1
            continue

        if estado == "comentario_bloco":
            atual.append(char)
            if char == "*" and seguinte == "/":
                atual.append(seguinte)
                estado = "normal"
                i += 2
            else:
                i += 1
            continue

        if estado == "texto":
            atual.append(char)
            if char == "\\" and seguinte:
                atual.append(seguinte)
                i += 2
                continue
            if char == quote:
                if seguinte == quote:
                    atual.append(seguinte)
                    i += 2
                    continue
                estado = "normal"
            i += 1
            continue

        if char == "-" and seguinte == "-":
            atual.extend((char, seguinte))
            estado = "comentario_linha"
            i += 2
            continue

        if char == "/" and seguinte == "*":
            atual.extend((char, seguinte))
            estado = "comentario_bloco"
            i += 2
            continue

        if char in ("'", '"', "`"):
            atual.append(char)
            quote = char
            estado = "texto"
            i += 1
            continue

        if char == ";":
            comando = "".join(atual).strip()
            if re.sub(r"(?m)^\s*--.*$", "", comando).strip():
                partes.append(comando)
            atual = []
            i += 1
            continue

        atual.append(char)
        i += 1

    comando = "".join(atual).strip()
    if re.sub(r"(?m)^\s*--.*$", "", comando).strip():
        partes.append(comando)
    return partes


def aprovado(regra: dict) -> bool:
    valor, minimo, maximo = regra["valor"], regra["minimo"], regra["maximo"]
    if minimo is None and maximo is None:
        return True
    if valor is None:
        return False
    return (minimo is None or valor >= minimo) and (maximo is None or valor <= maximo)


def referencias_sql(sql: str) -> list[str]:
    """Retorna tabelas distintas lidas pela consulta, sem contar a mesma origem duas vezes."""
    return list(dict.fromkeys(_REFERENCIAS_SQL.findall(sql)))


def quantidade_linhas(client, tabela: str) -> int | None:
    """Lê num_rows dos metadados do BigQuery, sem executar uma consulta de contagem."""
    try:
        valor = client.get_table(tabela).num_rows
        return None if valor is None else int(valor)
    except Exception as erro:
        log.debug("contagem de metadados indisponível para %s: %s", tabela, erro)
        return None


def total_linhas_metadados(client, tabelas: list[str]) -> int | None:
    """Soma contagens de metadados; retorna None se alguma origem não informar num_rows."""
    unicas = list(dict.fromkeys(tabelas))
    if not unicas:
        return None
    contagens = [quantidade_linhas(client, tabela) for tabela in unicas]
    if any(valor is None for valor in contagens):
        return None
    return sum(contagens)


def linhas_entrada_sql(client, sql: str) -> int | None:
    return total_linhas_metadados(client, referencias_sql(sql))


def linhas_saida_sql(client, sql: str) -> int | None:
    destino = _DESTINO_SQL.search(sql)
    return quantidade_linhas(client, destino.group(1)) if destino else None


def limpar_backups(client, backups: dict[str, str | None], preservar: bool = False) -> None:
    """Remove backups somente quando uma recuperação manual não for necessária."""
    if preservar:
        return
    for backup in backups.values():
        if backup:
            try:
                client.delete_table(backup, not_found_ok=True)
            except Exception:
                log.warning("não foi possível remover backup temporário %s", backup)


class Executor:
    """Roda consultas respeitando o limite por consulta e o limite total."""

    def __init__(self, client, settings):
        from google.cloud import bigquery

        self.bigquery = bigquery
        self.client = client
        self.settings = settings
        self.bytes = 0

    def rodar(self, sql: str) -> list[dict]:
        teto = job_byte_cap(
            self.settings.max_query_bytes_billed,
            self.settings.max_silver_bytes_billed - self.bytes,
        )
        config = self.bigquery.QueryJobConfig(maximum_bytes_billed=teto)
        job = self.client.query(sql, job_config=config, location=self.settings.bq_location)
        linhas = [dict(linha) for linha in job.result()]
        self.bytes += int(job.total_bytes_processed or 0)
        return linhas


def tabela_existe(client, nome: str) -> bool:
    try:
        client.get_table(nome)
        return True
    except Exception as erro:
        from google.api_core.exceptions import NotFound

        if isinstance(erro, NotFound):
            return False
        raise


def gravar_resultados(client, settings, run_id: str, regras: list[dict]) -> None:
    agora = datetime.now(timezone.utc).isoformat()
    projeto, camadas = settings.project_id, settings.config["datasets"]
    linhas = [
        {
            "run_id": run_id,
            "layer": "silver",
            "checked_at": agora,
            "check_name": r["regra"],
            "table_name": (
                f"{projeto}.{camadas['bronze']}.{r['tabela']}"
                if r["tabela"] == "eventos_stream"
                else f"{projeto}.{camadas['silver_work']}.{r['tabela']}"
            ),
            "severity": r["severidade"],
            "passed": r["passou"],
            "metric_value": r["valor"],
            "min_value": r["minimo"],
            "max_value": r["maximo"],
            "error": None,
        }
        for r in regras
    ]
    erros = client.insert_rows_json(settings.table("ops", "dq_results"), linhas)
    if erros:
        raise RuntimeError(f"erro ao gravar ops.dq_results: {erros[:3]}")


def salvar_relatorio(run_id: str, relatorio: dict) -> None:
    caminho = ROOT / "evidencias" / f"silver_{run_id}.json"
    caminho.parent.mkdir(exist_ok=True)
    caminho.write_text(json.dumps(relatorio, ensure_ascii=False, indent=2), encoding="utf-8")
    log.info("relatório salvo em %s", caminho)


def run_silver(client, settings, run_id: str, tracker, simulate_failure: bool = False) -> dict:
    valores = {
        "projeto": settings.project_id,
        **settings.config["datasets"],
        "run_id": run_id,
        "versao": VERSAO,
        "join_minimo": settings.config["quality"]["join_match_min"],
        "profile_match_min": settings.config["quality"].get("profile_match_min", 0.50),
        "microdata_official_match_min": settings.config["quality"].get("microdata_official_match_min", 0.98),
        "cobertura_minima": (
            COBERTURA_SIMULADA
            if simulate_failure
            else settings.config["quality"].get("coverage_minimum", 0.95)
        ),
    }
    bq = Executor(client, settings)
    arquivos = sorted(SQL_DIR.glob("[0-9]*.sql"))
    tabelas = [arquivo.stem.split("_", 1)[1] for arquivo in arquivos]
    tabelas = [{"meta_brasil": "meta_alfabetizacao_brasil",
                "meta_uf": "meta_alfabetizacao_uf",
                "meta_municipio": "meta_alfabetizacao_municipio"}.get(t, t) for t in tabelas]

    # 1. transforma tudo na área de trabalho (silver_work)
    for arquivo in arquivos:
        with tracker.step(f"silver:{arquivo.stem}") as metricas:
            antes = bq.bytes
            total_entrada = 0
            total_saida = 0
            entrada_completa = True
            saida_completa = True
            for sql in comandos(arquivo.read_text(encoding="utf-8"), valores):
                entrada = linhas_entrada_sql(client, sql)
                if entrada is None:
                    entrada_completa = False
                else:
                    total_entrada += entrada
                bq.rodar(sql)
                saida = linhas_saida_sql(client, sql)
                if saida is None:
                    saida_completa = False
                else:
                    total_saida += saida
            metricas["rows_in"] = total_entrada if entrada_completa else None
            metricas["rows_out"] = total_saida if saida_completa else None
            metricas["bytes_processed"] = bq.bytes - antes
            log.info("%s concluído", arquivo.name)

    # 2. valida
    with tracker.step("silver:qualidade") as metricas:
        antes = bq.bytes
        regras = []
        consultas_qualidade = comandos(
            (SQL_DIR / "qualidade.sql").read_text(encoding="utf-8"), valores
        )
        tabelas_lidas = [
            referencia for sql in consultas_qualidade for referencia in referencias_sql(sql)
        ]
        for sql in consultas_qualidade:
            regras += bq.rodar(sql)
        volume = (SQL_DIR / "volume.sql").read_text(encoding="utf-8")
        for tabela in ("alunos", "municipio", "uf"):
            if tabela_existe(client, settings.table("silver", tabela)):
                for sql in comandos(volume, {**valores, "tabela": tabela}):
                    tabelas_lidas.extend(referencias_sql(sql))
                    regras += bq.rodar(sql)
        metricas["rows_in"] = total_linhas_metadados(client, tabelas_lidas)
        for regra in regras:
            regra["passou"] = aprovado(regra)
            log.info("%s[%s] = %s (%s)", regra["regra"], regra["tabela"], regra["valor"],
                     "OK" if regra["passou"] else "FALHOU")
        gravar_resultados(client, settings, run_id, regras)
        metricas["bytes_processed"] = bq.bytes - antes
        metricas["rows_out"] = len(regras)

        relatorio = {
            "run_id": run_id,
            "transform_version": VERSAO,
            "quality_checks": len(regras),
            "quality_passed": sum(r["passou"] for r in regras),
            "quality_failed": sum(not r["passou"] for r in regras),
            "bytes_processed": bq.bytes,
        }
        bloqueios = [
            f"{r['regra']}[{r['tabela']}] = {r['valor']}"
            for r in regras if r["severidade"] == "bloqueante" and not r["passou"]
        ]
        if bloqueios:
            salvar_relatorio(run_id, {**relatorio, "published": False, "blocking": bloqueios})
            raise QualityGateError("regras bloqueantes falharam: " + "; ".join(bloqueios))

    # 3. publica (só chega aqui se nenhuma regra bloqueante falhou)
    with tracker.step("silver:publicar") as metricas:
        # Guarda a versão anterior antes de substituir qualquer tabela publicada.
        # Se uma cópia falhar, restaura o que já foi alterado.
        from google.cloud import bigquery

        config = bigquery.CopyJobConfig(write_disposition="WRITE_TRUNCATE")
        backups: dict[str, str | None] = {}
        publicadas: list[str] = []
        preservar_backups = False
        sufixo = re.sub(r"[^a-zA-Z0-9_]", "_", run_id)[:40]
        metricas["rows_in"] = total_linhas_metadados(
            client, [settings.table("silver_work", tabela) for tabela in tabelas]
        )
        try:
            for tabela in tabelas:
                destino = settings.table("silver", tabela)
                backup = settings.table("silver_work", f"__backup_{sufixo}_{tabela}")
                if tabela_existe(client, destino):
                    client.copy_table(destino, backup, job_config=config,
                                      location=settings.bq_location).result()
                    backups[tabela] = backup
                else:
                    backups[tabela] = None

            for tabela in tabelas:
                client.copy_table(
                    settings.table("silver_work", tabela),
                    settings.table("silver", tabela),
                    job_config=config,
                    location=settings.bq_location,
                ).result()
                publicadas.append(tabela)
        except Exception:
            log.exception("falha ao publicar Silver; iniciando restauração")
            falhas_restauracao = []
            for tabela in reversed(publicadas):
                destino = settings.table("silver", tabela)
                backup = backups.get(tabela)
                try:
                    if backup:
                        client.copy_table(backup, destino, job_config=config,
                                          location=settings.bq_location).result()
                    else:
                        client.delete_table(destino, not_found_ok=True)
                except Exception as erro_restauracao:
                    falhas_restauracao.append((destino, str(erro_restauracao)))
                    log.exception("falha ao restaurar tabela %s", destino)
            if falhas_restauracao:
                preservar_backups = True
                log.critical(
                    "backups preservados em silver_work para recuperação manual: %s",
                    {tabela: backup for tabela, backup in backups.items() if backup},
                )
            raise
        finally:
            # Se qualquer restauração falhar, manter os backups evita perder a única
            # cópia recuperável da publicação anterior.
            limpar_backups(client, backups, preservar=preservar_backups)
        metricas["rows_out"] = total_linhas_metadados(
            client, [settings.table("silver", tabela) for tabela in tabelas]
        )

    relatorio["published"] = True
    relatorio["published_tables"] = [settings.table("silver", t) for t in tabelas]
    salvar_relatorio(run_id, relatorio)
    return relatorio
