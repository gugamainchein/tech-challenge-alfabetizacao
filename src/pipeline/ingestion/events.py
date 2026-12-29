import json
import math
from dataclasses import asdict, dataclass
from datetime import datetime

EVENT_TYPES = {"atualizacao_indicador", "nova_medicao", "atualizacao_meta"}


@dataclass
class Event:
    event_id: str
    event_type: str
    produced_at: str
    id_municipio: str
    ano: int
    rede: str
    serie: int
    valor: float
    origem: str = "simulado"

    def to_bytes(self) -> bytes:
        return json.dumps(asdict(self), ensure_ascii=False).encode("utf-8")


def parse(payload: bytes) -> tuple[Event | None, str | None]:
    try:
        data = json.loads(payload)
        if not isinstance(data, dict):
            return None, "payload precisa ser um objeto JSON"
        if "origem" not in data:
            return None, "origem obrigatória; informe 'simulado' explicitamente"
        event = Event(**data)
        if not isinstance(event.event_type, str):
            return None, "event_type precisa ser texto"
        if not isinstance(event.produced_at, str):
            return None, "produced_at precisa ser texto ISO-8601"
        if isinstance(event.valor, bool):
            return None, "valor precisa ser numérico, não booleano"
        if isinstance(event.ano, bool) or not isinstance(event.ano, int):
            return None, "ano precisa ser inteiro"
        if isinstance(event.serie, bool) or not isinstance(event.serie, int):
            return None, "serie precisa ser inteiro"
        if not isinstance(event.rede, str):
            return None, "rede precisa ser texto"
        value = float(event.valor)
        year = event.ano
        series = event.serie
        produced_at = datetime.fromisoformat(event.produced_at.replace("Z", "+00:00"))
    except (ValueError, TypeError, KeyError, AttributeError) as exc:
        return None, f"payload inválido: {exc}"

    if isinstance(event.event_id, bool) or not isinstance(event.event_id, (str, int)) or not str(event.event_id).strip():
        return None, "event_id precisa ser texto ou inteiro não vazio"
    if event.event_type not in EVENT_TYPES:
        return None, f"event_type desconhecido: {event.event_type}"
    if produced_at.tzinfo is None or produced_at.utcoffset() is None:
        return None, "produced_at precisa conter timezone"
    if not math.isfinite(value) or not (0 <= value <= 100):
        return None, f"valor fora da faixa: {event.valor}"
    if not str(event.id_municipio).isdigit() or len(str(event.id_municipio)) != 7:
        return None, f"id_municipio inválido: {event.id_municipio}"
    if not (2000 <= year <= 2100):
        return None, f"ano fora da faixa permitida: {year}"
    if series <= 0:
        return None, f"serie inválida: {series}"
    if not event.rede or not str(event.rede).strip():
        return None, "rede obrigatória"
    if event.origem != "simulado":
        return None, "origem do produtor deve ser 'simulado'"

    event.event_id = str(event.event_id).strip()
    event.ano = year
    event.serie = series
    event.valor = value
    event.id_municipio = str(event.id_municipio)
    event.rede = str(event.rede).strip().upper()
    return event, None
