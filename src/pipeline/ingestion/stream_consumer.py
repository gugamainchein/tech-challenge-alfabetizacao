from __future__ import annotations

import logging
from dataclasses import asdict
from datetime import datetime, timezone

from google.cloud import bigquery, pubsub_v1

from pipeline.ingestion.events import parse
from pipeline.settings import Settings

log = logging.getLogger(__name__)


def consume_batch(settings: Settings, bq: bigquery.Client, max_messages: int = 200) -> dict:
    """Processa um micro-lote do Pub/Sub.

    Invalid events are persisted in bronze.eventos_invalidos and forwarded to
    the configured DLQ before acknowledgement. Silver performs durable dedup
    across different micro-batches using event_id.
    """
    if max_messages <= 0:
        raise ValueError("max_messages precisa ser maior que zero")

    subscriber = pubsub_v1.SubscriberClient()
    publisher = pubsub_v1.PublisherClient()
    sub = subscriber.subscription_path(settings.project_id, settings.subscription)
    dlq = publisher.topic_path(settings.project_id, settings.dlq_topic)
    try:
        response = subscriber.pull(
            request={"subscription": sub, "max_messages": max_messages}, timeout=30
        )
        now = datetime.now(timezone.utc)
        ingested_at = now.isoformat()
        valid: list[dict] = []
        invalid: list[dict] = []
        ack_ids: list[str] = []
        latencies: list[float] = []

        for received in response.received_messages:
            ack_ids.append(received.ack_id)
            event, error = parse(received.message.data)
            if error:
                invalid.append({
                    "message_id": received.message.message_id,
                    "payload": received.message.data.decode("utf-8", "replace"),
                    "error": error,
                    "ingested_at": ingested_at,
                })
                continue
            assert event is not None
            produced = datetime.fromisoformat(event.produced_at.replace("Z", "+00:00"))
            measured = (now - produced).total_seconds() * 1000
            if measured < 0:
                invalid.append({
                    "message_id": received.message.message_id,
                    "payload": received.message.data.decode("utf-8", "replace"),
                    "error": "produced_at não pode estar no futuro em relação à ingestão",
                    "ingested_at": ingested_at,
                })
                continue
            latency_ms = round(measured, 2)
            latencies.append(latency_ms)
            valid.append({**asdict(event), "latency_ms": latency_ms, "ingested_at": ingested_at})

        # grava válidos e inválidos antes do ack
        if valid:
            # A Bronze registra o que foi recebido, inclusive repetição de event_id.
            # A deduplicação persistente é feita na Silver e permanece auditável.
            _insert(bq, settings.table("bronze", "eventos_stream"), valid)
        if invalid:
            _insert(
                bq, settings.table("bronze", "eventos_invalidos"), invalid,
                [str(row["message_id"]) for row in invalid],
            )
            for row in invalid:
                publisher.publish(
                    dlq,
                    row["payload"].encode("utf-8", "replace"),
                    source_message_id=str(row["message_id"]),
                    validation_error=str(row["error"])[:900],
                ).result(timeout=30)

        if ack_ids:
            subscriber.acknowledge(request={"subscription": sub, "ack_ids": ack_ids})

        average_latency = round(sum(latencies) / len(latencies), 2) if latencies else None
        return {
            "received": len(ack_ids),
            "valid": len(valid),
            "invalid": len(invalid),
            "latency_ms": average_latency,
        }
    finally:
        subscriber.close()
        publisher.close()


def _insert(
    bq: bigquery.Client, table: str, rows: list[dict], row_ids: list[str] | None = None
) -> None:
    errors = bq.insert_rows_json(table, rows, row_ids=row_ids)
    if errors:
        raise RuntimeError(f"falha ao inserir em {table}: {errors[:3]}")
