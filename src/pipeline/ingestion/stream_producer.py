from __future__ import annotations

import logging
import random
import uuid
from datetime import datetime, timezone

from pipeline.ingestion.events import EVENT_TYPES, Event
from pipeline.settings import Settings

log = logging.getLogger(__name__)



def _payload_kind(roll: float, has_previous_payload: bool, dup_rate: float, bad_rate: float) -> str:
    """Classifica uma mensagem sem aplicar a taxa de duplicidade antes do primeiro evento válido."""
    duplicate_threshold = dup_rate if has_previous_payload else 0.0
    if has_previous_payload and roll < duplicate_threshold:
        return "duplicate"
    if roll < duplicate_threshold + bad_rate:
        return "invalid"
    return "new"

def fake_event(
    municipios: list[str], ano: int = 2025, serie: int = 2, rede: str | None = None
) -> Event:
    """Gera um evento sintético identificado como simulado."""
    return Event(
        event_id=str(uuid.uuid4()),
        event_type=random.choice(sorted(EVENT_TYPES)),
        produced_at=datetime.now(timezone.utc).isoformat(),
        id_municipio=random.choice(municipios),
        ano=ano,
        rede=rede or "",
        serie=serie,
        valor=round(random.uniform(20, 95), 2),
    )


def produce(
    settings: Settings,
    municipios: list[str],
    n: int,
    dup_rate: float | None = None,
    bad_rate: float | None = None,
) -> dict:
    """Publica eventos válidos, duplicados e inválidos para exercitar o consumidor."""
    stream_cfg = settings.config.get("streaming", {})
    dup_rate = stream_cfg.get("dup_rate", 0.05) if dup_rate is None else dup_rate
    bad_rate = stream_cfg.get("bad_rate", 0.03) if bad_rate is None else bad_rate
    default_year = stream_cfg.get("default_year", 2025)
    default_serie = stream_cfg.get("default_serie", 2)
    default_network = stream_cfg.get("default_network")

    if not default_network or not str(default_network).strip():
        raise RuntimeError(
            "Defina streaming.default_network em config/pipeline.yaml com o código "
            "de rede confirmado no dicionário oficial."
        )
    if not municipios:
        raise ValueError("Informe ao menos um código IBGE de município para simular eventos.")
    if n <= 0:
        raise ValueError("n precisa ser maior que zero")
    if not 0 <= dup_rate <= 1 or not 0 <= bad_rate <= 1 or dup_rate + bad_rate > 1:
        raise ValueError("dup_rate e bad_rate devem estar entre 0 e 1 e somar no máximo 1")

    from google.cloud import pubsub_v1

    publisher = pubsub_v1.PublisherClient()
    topic = publisher.topic_path(settings.project_id, settings.topic)
    pending = []
    last_payload: bytes | None = None
    try:
        for _ in range(n):
            roll = random.random()
            action = _payload_kind(roll, last_payload is not None, dup_rate, bad_rate)
            if action == "duplicate":
                payload = last_payload
            elif action == "invalid":
                payload = b'{"event_id": "x", "valor": "abc"}'
            else:
                payload = fake_event(
                    municipios,
                    ano=default_year,
                    serie=default_serie,
                    rede=str(default_network),
                ).to_bytes()
                last_payload = payload
            pending.append(publisher.publish(topic, payload))

        for future in pending:
            future.result(timeout=60)
    finally:
        publisher.close()

    log.info("%d mensagens publicadas em %s", n, topic)
    return {"published": len(pending)}
