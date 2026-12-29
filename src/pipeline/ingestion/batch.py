from __future__ import annotations

import logging
from dataclasses import dataclass
from datetime import date

from google.cloud import bigquery

from pipeline.settings import Settings
from pipeline.costs import job_byte_cap

log = logging.getLogger(__name__)


@dataclass(frozen=True)
class BatchPlan:
    table: str
    select_sql: str
    export_sql: str
    uri: str
    estimated_bytes: int


def build_select(settings: Settings, table: str, run_id: str) -> str:
    cols = settings.config["tables"][table]["columns"]
    cols = cols if isinstance(cols, str) else ", ".join(cols)
    safe_run_id = run_id.replace("'", "''")
    return f"""
        SELECT {cols},
               CURRENT_TIMESTAMP() AS _ingested_at,
               '{safe_run_id}' AS _run_id,
               'oficial' AS _origem
        FROM `{settings.source_table(table)}`"""


def plan_extract(client: bigquery.Client, settings: Settings, table: str, run_id: str) -> BatchPlan:
    """Dry-run da exportação e destino no GCS."""
    select = build_select(settings, table, run_id)
    cfg = bigquery.QueryJobConfig(dry_run=True, use_query_cache=False)
    dry_job = client.query(select, job_config=cfg, location=settings.bq_location)
    if dry_job.total_bytes_processed is None:
        raise RuntimeError(f"{table}: BigQuery não retornou estimativa do dry run.")
    scanned = int(dry_job.total_bytes_processed)
    if scanned > settings.max_query_bytes_billed:
        raise RuntimeError(
            f"{table}: dry run estimou {scanned:,} bytes, acima do limite por job "
            f"MAX_QUERY_BYTES_BILLED={settings.max_query_bytes_billed:,}."
        )
    uri = (
        f"gs://{settings.bucket}/bronze/{table}/"
        f"ingestion_date={date.today().isoformat()}/run_id={run_id}/*.parquet"
    )
    export_sql = f"""EXPORT DATA OPTIONS (
      uri = '{uri}', format = 'PARQUET', compression = 'SNAPPY', overwrite = false
    ) AS {select}"""
    return BatchPlan(table, select, export_sql, uri, scanned)


def execute_plan(
    client: bigquery.Client,
    settings: Settings,
    plan: BatchPlan,
    max_bytes_billed: int | None = None,
) -> dict:
    """Exporta uma tabela respeitando os limites."""
    cap = job_byte_cap(
        settings.max_query_bytes_billed,
        max_bytes_billed if max_bytes_billed is not None else settings.max_query_bytes_billed,
    )
    config = bigquery.QueryJobConfig(
        maximum_bytes_billed=cap,
        use_query_cache=False,
    )
    job = client.query(plan.export_sql, job_config=config, location=settings.bq_location)
    job.result()
    actual = int(job.total_bytes_processed or 0)
    if actual > plan.estimated_bytes:
        log.warning(
            "%s: bytes processados (%s) ficaram acima do dry run (%s); "
            "o limite máximo do job ainda foi aplicado.",
            plan.table, actual, plan.estimated_bytes,
        )
    return {
        "table": plan.table,
        "job_id": job.job_id,
        "bytes_processed": actual,
        "dry_run_bytes": plan.estimated_bytes,
        "uri": plan.uri,
    }


def extract_to_bronze(client: bigquery.Client, settings: Settings, table: str, run_id: str) -> dict:
    """Exporta uma única tabela."""
    plan = plan_extract(client, settings, table, run_id)
    return execute_plan(client, settings, plan)
