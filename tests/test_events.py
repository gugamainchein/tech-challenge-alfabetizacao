import json

from pipeline.ingestion.events import Event, parse


def valid_event(**overrides):
    data = dict(
        event_id="abc",
        event_type="nova_medicao",
        produced_at="2026-01-01T00:00:00+00:00",
        id_municipio="3550308",
        ano=2025,
        rede="publica",
        serie=2,
        valor=61.5,
    )
    data.update(overrides)
    return Event(**data)


def test_parse_valid():
    event, error = parse(valid_event().to_bytes())
    assert error is None
    assert event.origem == "simulado"


def test_parse_broken_json():
    event, error = parse(b"{nao e json")
    assert event is None and error


def test_parse_missing_fields():
    _, error = parse(json.dumps({"event_id": "x"}).encode())
    assert error


def test_parse_out_of_range():
    _, error = parse(valid_event(valor=140).to_bytes())
    assert "faixa" in error


def test_parse_bad_municipio():
    _, error = parse(valid_event(id_municipio="35").to_bytes())
    assert "id_municipio" in error


def test_parse_rejects_non_finite_values():
    _, error = parse(valid_event(valor=float("nan")).to_bytes())
    assert error and "faixa" in error


def test_parse_rejects_naive_timestamp():
    _, error = parse(valid_event(produced_at="2026-01-01T00:00:00").to_bytes())
    assert error and "timezone" in error


def test_parse_rejects_boolean_event_id_and_numeric_fields():
    for payload in (
        valid_event(event_id=True).to_bytes(),
        valid_event(valor=True).to_bytes(),
        valid_event(ano=2025.5).to_bytes(),
        valid_event(serie=True).to_bytes(),
        valid_event(rede=123).to_bytes(),
    ):
        event, error = parse(payload)
        assert event is None
        assert error


def test_parse_requires_explicit_event_origin():
    payload = json.loads(valid_event().to_bytes())
    payload.pop("origem")
    event, error = parse(json.dumps(payload).encode())
    assert event is None
    assert "origem obrigatória" in error


def test_stream_distribution_does_not_apply_duplicate_rate_before_first_valid_event():
    from pipeline.ingestion.stream_producer import _payload_kind

    assert _payload_kind(0.05, False, dup_rate=0.05, bad_rate=0.03) == "new"
    assert _payload_kind(0.02, False, dup_rate=0.05, bad_rate=0.03) == "invalid"
    assert _payload_kind(0.02, True, dup_rate=0.05, bad_rate=0.03) == "duplicate"
    assert _payload_kind(0.06, True, dup_rate=0.05, bad_rate=0.03) == "invalid"
