from __future__ import annotations

import argparse
import json
import logging
import sys
from pathlib import Path
from typing import Any

from pipeline.ingestion.external_tables import BRONZE_TABLES, sync_external_tables
from pipeline.monitoring.alerts import notify_failure
from pipeline.monitoring.runs import RunTracker, new_run_id
from pipeline.settings import ROOT, get_settings
from pipeline.silver import run_silver

log = logging.getLogger("pipeline")
SQL_DIR = ROOT / "sql"


def _sync_bronze(client: Any, settings: Any) -> dict[str, dict[str, object]]:
    manifest = sync_external_tables(client, settings)
    log.info("External Tables sincronizadas para snapshot %s", manifest["_snapshot"]["run_id"])
    return manifest


def _inspect_bronze(client: Any, settings: Any, manifest: dict[str, dict[str, object]]) -> Path:
    report: dict[str, Any] = {
        "snapshot": manifest.get("_snapshot", {}),
        "tables": {},
        "note": "Relatório de metadados; não executa SELECT nas tabelas.",
    }
    for name in BRONZE_TABLES:
        ref = settings.table("bronze", name)
        table = client.get_table(ref)
        report["tables"][name] = {
            "table": ref,
            "num_rows_metadata": table.num_rows,
            "external_uris": list(table.external_data_configuration.source_uris),
            "schema": [
                {"name": field.name, "type": field.field_type, "mode": field.mode}
                for field in table.schema
            ],
        }
    path = ROOT / "evidencias" / "bronze_schema_report.json"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    log.info("Relatório de schemas salvo em %s", path)
    return path


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(prog="pipeline")
    sub = parser.add_subparsers(dest="cmd", required=True)
    sub.add_parser("plan-batch", help="estima bytes das sete extrações sem exportar dados")
    sub.add_parser("batch", help="extrai fontes oficiais para Parquet no GCS")
    sub.add_parser("sync-bronze", help="registra External Tables para Parquets já existentes")
    sub.add_parser("inspect-bronze", help="sincroniza e exporta schemas sem ler dados")
    silver_parser = sub.add_parser("silver", help="transforma, valida e publica Silver no BigQuery")
    silver_parser.add_argument(
        "--simular-falha", action="store_true", help="reprova o gate de propósito, sem publicar"
    )
    p = sub.add_parser("produce", help="publica eventos simulados no Pub/Sub")
    p.add_argument("--n", type=int, default=500)
    sub.add_parser("consume", help="consome um micro-lote do Pub/Sub")
    args = parser.parse_args(argv)

    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(levelname)s %(name)s %(message)s",
    )
    # Dependências de cloud são importadas somente após o parser. Assim, `--help`
    # funciona sem credenciais ou instalação dos SDKs do GCP.
    from google.cloud import bigquery
    from pipeline.ingestion import batch, stream_consumer, stream_producer

    settings = get_settings()
    client = bigquery.Client(project=settings.project_id, location=settings.bq_location)
    run_id = new_run_id()
    tracker = RunTracker(client, settings.table("ops", "pipeline_runs"), run_id, args.cmd)

    try:
        with tracker.step(f"command:{args.cmd}"):
            if args.cmd in ("plan-batch", "batch"):
                # Estima todas as tabelas antes de exportar qualquer uma. O comando
                # plan-batch termina aqui: não cria arquivos nem inicia exportações.
                plans = [
                    batch.plan_extract(client, settings, table, run_id)
                    for table in settings.config["tables"]
                ]
                total_estimate = sum(plan.estimated_bytes for plan in plans)
                plan_report = {
                    "mode": "dry_run_only" if args.cmd == "plan-batch" else "preflight_before_export",
                    "total_estimated_bytes": total_estimate,
                    "max_batch_bytes_billed": settings.max_batch_bytes_billed,
                    "within_configured_cap": total_estimate <= settings.max_batch_bytes_billed,
                    "tables": [
                        {"table": plan.table, "estimated_bytes": plan.estimated_bytes,
                         "estimated_mib": round(plan.estimated_bytes / (1024 * 1024), 2)}
                        for plan in plans
                    ],
                }
                print(json.dumps(plan_report, ensure_ascii=False, indent=2))
                if args.cmd == "plan-batch":
                    log.info("Somente dry-run concluído; nenhum Parquet foi exportado.")
                    if total_estimate > settings.max_batch_bytes_billed:
                        log.warning(
                            "Estimativa excede MAX_BATCH_BYTES_BILLED. Nenhuma exportação foi iniciada."
                        )
                    return 0
                if total_estimate > settings.max_batch_bytes_billed:
                    raise RuntimeError(
                        f"Preflight Bronze estimou {total_estimate:,} bytes, acima do limite total "
                        f"MAX_BATCH_BYTES_BILLED={settings.max_batch_bytes_billed:,}. Nenhuma exportação foi iniciada."
                    )
                log.info("Preflight Bronze aprovado: %s bytes estimados para %s tabelas.",
                         total_estimate, len(plans))
                actual_batch_bytes = 0
                for plan in plans:
                    remaining = settings.max_batch_bytes_billed - actual_batch_bytes
                    if remaining <= 0:
                        raise RuntimeError(
                            "O orçamento total da Bronze foi consumido; as próximas exportações foram interrompidas."
                        )
                    with tracker.step(f"bronze:{plan.table}") as metrics:
                        info = batch.execute_plan(
                            client, settings, plan, max_bytes_billed=remaining
                        )
                        actual_batch_bytes += info["bytes_processed"]
                        metrics["bytes_processed"] = info["bytes_processed"]
                        log.info("%s exportada, job %s", plan.table, info["job_id"])
                with tracker.step("bronze:external_tables"):
                    _sync_bronze(client, settings)
            elif args.cmd in ("sync-bronze", "inspect-bronze"):
                with tracker.step("bronze:external_tables"):
                    manifest = _sync_bronze(client, settings)
                if args.cmd == "inspect-bronze":
                    _inspect_bronze(client, settings, manifest)
            elif args.cmd == "silver":
                run_silver(client, settings, run_id, tracker, args.simular_falha)
            elif args.cmd == "produce":
                with tracker.step("streaming:produce") as metrics:
                    # Evita SELECT DISTINCT na fonte pública: LIMIT não reduz bytes escaneados.
                    municipios = settings.config.get("streaming", {}).get(
                        "municipality_sample", []
                    )
                    res = stream_producer.produce(settings, municipios=municipios, n=args.n)
                    metrics["rows_out"] = res["published"]
            elif args.cmd == "consume":
                with tracker.step("streaming:consume") as metrics:
                    batch_size = settings.config.get("streaming", {}).get("batch_size", 200)
                    res = stream_consumer.consume_batch(settings, client, max_messages=batch_size)
                    metrics["rows_in"] = res["received"]
                    metrics["rows_out"] = res["valid"]
                    metrics["latency_ms"] = res.get("latency_ms")
    except Exception as exc:
        log.exception("execução %s falhou", run_id)
        notify_failure(settings.alert_webhook, run_id, args.cmd, str(exc))
        return 1

    log.info("execução %s concluída", run_id)
    return 0


if __name__ == "__main__":
    sys.exit(main())
