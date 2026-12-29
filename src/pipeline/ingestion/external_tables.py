"""Cria/atualiza tabelas externas da Bronze a partir dos Parquets do GCS.

O script usa somente chamadas de metadados do Cloud Storage e BigQuery. Ele nao
executa SELECT nos arquivos e, portanto, nao inicia um job de leitura de dados.
"""

from __future__ import annotations

import logging
import re
from collections import defaultdict
from dataclasses import dataclass
from typing import Iterable

from typing import Any

log = logging.getLogger(__name__)

BRONZE_TABLES = (
    "alunos",
    "municipio",
    "uf",
    "meta_alfabetizacao_brasil",
    "meta_alfabetizacao_uf",
    "meta_alfabetizacao_municipio",
    "dicionario",
)

_RUN_PATH = re.compile(
    r"(?:^|/)ingestion_date=(?P<date>\d{4}-\d{2}-\d{2})/run_id=(?P<run>[A-Za-z0-9_-]+)/"
)


@dataclass(frozen=True)
class BronzeRun:
    run_id: str
    ingestion_date: str
    uris: tuple[str, ...]
    total_bytes: int


def _parse_run(object_name: str) -> tuple[str, str] | None:
    match = _RUN_PATH.search(object_name)
    if not match:
        return None
    return match.group("date"), match.group("run")


def find_latest_common_run(
    table_objects: dict[str, Iterable[tuple[str, int]]],
    bucket: str,
) -> tuple[str, dict[str, BronzeRun]]:
    """Encontra o run_id mais recente que contem Parquet para todas as tabelas.

    Exige um snapshot batch completo para evitar misturar tabelas de execucoes
    diferentes. O historico permanece no GCS; as external tables apontam para o
    ultimo snapshot completo para limitar leituras repetidas.
    """
    grouped: dict[str, dict[str, list[tuple[str, int]]]] = {}
    dates: dict[str, str] = {}

    for table, objects in table_objects.items():
        by_run: dict[str, list[tuple[str, int]]] = defaultdict(list)
        for object_name, size in objects:
            if not object_name.lower().endswith(".parquet"):
                continue
            parsed = _parse_run(object_name)
            if not parsed:
                continue
            ingestion_date, run_id = parsed
            by_run[run_id].append((object_name, size))
            dates[run_id] = max(dates.get(run_id, "0000-00-00"), ingestion_date)
        grouped[table] = by_run

    if not grouped:
        raise RuntimeError("Nenhuma tabela Bronze foi configurada para sincronizacao.")

    common_runs = set.intersection(*(set(runs) for runs in grouped.values()))
    if not common_runs:
        detail = "; ".join(
            f"{table}: {len(runs)} run(s) com Parquet" for table, runs in grouped.items()
        )
        raise RuntimeError(
            "Nao existe um run_id completo compartilhado por todas as tabelas Bronze. "
            "Execute o batch completo e tente novamente. " + detail
        )

    selected_run = max(common_runs, key=lambda run: (dates[run], run))
    result: dict[str, BronzeRun] = {}
    for table, runs in grouped.items():
        objects = sorted(runs[selected_run])
        result[table] = BronzeRun(
            run_id=selected_run,
            ingestion_date=dates[selected_run],
            uris=tuple(f"gs://{bucket}/{name}" for name, _ in objects),
            total_bytes=sum(size for _, size in objects),
        )
    return selected_run, result




def validate_storage_bigquery_location(bucket_location: str, dataset_location: str) -> None:
    """Bucket e dataset precisam estar na mesma localização."""
    bucket = (bucket_location or "").strip().upper()
    dataset = (dataset_location or "").strip().upper()
    if not bucket or not dataset:
        raise RuntimeError(
            "Não foi possível identificar a localização do bucket GCS e do dataset Bronze. "
            "A criação de tabelas externas foi interrompida."
        )
    if bucket != dataset:
        raise RuntimeError(
            f"Localizações incompatíveis: bucket GCS={bucket}, dataset BigQuery={dataset}. "
            "Tabelas externas exigem bucket e dataset na mesma localização. "
            "Ajuste BQ_LOCATION/var.bq_location no Terraform; nenhum arquivo foi lido."
        )


def _is_not_found(exc: Exception) -> bool:
    return getattr(exc, "code", None) == 404 or exc.__class__.__name__ == "NotFound"


def _build_external_table(
    table_ref: str,
    uris: list[str],
    run_id: str,
    ingestion_date: str,
) -> Any:
    from google.cloud import bigquery

    external = bigquery.ExternalConfig("PARQUET")
    external.source_uris = uris
    # Parquet é auto-descritivo: o BigQuery lê o schema do footer dos arquivos.
    # Autodetect é destinado principalmente a CSV/JSON/Sheets e não é necessário aqui.
    external.max_bad_records = 0

    table = bigquery.Table(table_ref)
    table.external_data_configuration = external
    table.description = (
        f"Bronze externa: Parquet no GCS. Snapshot {ingestion_date}, run_id {run_id}. "
        "Historico de arquivos preservado no bucket."
    )
    table.labels = {"camada": "bronze", "origem": "gcs-parquet"}
    return table


def sync_external_tables(
    client: Any,
    settings: Any,
    storage_client: Any | None = None,
) -> dict[str, dict[str, object]]:
    """Atualiza as sete tabelas externas da Bronze para o ultimo batch completo."""
    from google.cloud import storage

    storage_client = storage_client or storage.Client(project=settings.project_id)

    # Verificação de localização usa somente metadados. External Tables GCS exigem
    # co-localização com o dataset BigQuery e não devem disparar leitura de dados.
    bucket_metadata = storage_client.get_bucket(settings.bucket)
    bronze_dataset_id = settings.config["datasets"]["bronze"]
    bronze_dataset = client.get_dataset(f"{settings.project_id}.{bronze_dataset_id}")
    source_cfg = settings.config["source"]
    source_dataset = client.get_dataset(f"{source_cfg['project']}.{source_cfg['dataset']}")
    validate_storage_bigquery_location(bucket_metadata.location, bronze_dataset.location)
    validate_storage_bigquery_location(source_dataset.location, bronze_dataset.location)

    objects_by_table: dict[str, list[tuple[str, int]]] = {}
    for table in BRONZE_TABLES:
        prefix = f"bronze/{table}/"
        blobs = storage_client.list_blobs(settings.bucket, prefix=prefix)
        objects_by_table[table] = [
            (blob.name, int(blob.size or 0))
            for blob in blobs
            if blob.name.lower().endswith(".parquet")
        ]

    # Faz a escolha do mesmo snapshot para todas as tabelas, evitando joins
    # entre datas de ingestao diferentes.
    selected_run, runs = find_latest_common_run(objects_by_table, settings.bucket)

    manifest: dict[str, dict[str, object]] = {}
    for table_name in BRONZE_TABLES:
        run = runs[table_name]
        table_ref = settings.table("bronze", table_name)
        table = _build_external_table(
            table_ref,
            list(run.uris),
            run.run_id,
            run.ingestion_date,
        )
        try:
            existing = client.get_table(table_ref)
        except Exception as exc:  # noqa: BLE001 - diferenciar 404 de falha real
            if not _is_not_found(exc):
                raise
            client.create_table(table)
            action = "criada"
        else:
            if existing.external_data_configuration is None:
                raise RuntimeError(
                    f"{table_ref} ja existe como tabela fisica; nao sera substituida "
                    "automaticamente por uma tabela externa. Renomeie-a ou ajuste a Bronze."
                )
            client.update_table(
                table,
                ["external_data_configuration", "description", "labels"],
            )
            action = "atualizada"

        manifest[table_name] = {
            "table": table_ref,
            "run_id": run.run_id,
            "ingestion_date": run.ingestion_date,
            "files": len(run.uris),
            "bytes_in_gcs": run.total_bytes,
            "action": action,
        }
        log.info(
            "Tabela externa %s %s: %s arquivo(s), %.2f MiB, run_id=%s",
            table_ref,
            action,
            len(run.uris),
            run.total_bytes / (1024 * 1024),
            run.run_id,
        )

    manifest["_snapshot"] = {"run_id": selected_run}
    return manifest
