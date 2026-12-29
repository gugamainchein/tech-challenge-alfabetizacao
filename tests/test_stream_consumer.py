from __future__ import annotations

import importlib
import sys
from datetime import datetime, timezone
from types import ModuleType, SimpleNamespace

from pipeline.ingestion.events import Event
from pipeline.settings import Settings


class _FakeSubscriber:
    def __init__(self, messages):
        self.messages = messages
        self.acked = []
        self.closed = False

    def subscription_path(self, project, subscription):
        return f"projects/{project}/subscriptions/{subscription}"

    def pull(self, request, timeout):
        return SimpleNamespace(received_messages=self.messages)

    def acknowledge(self, request):
        self.acked.extend(request["ack_ids"])

    def close(self):
        self.closed = True


class _FakePublisher:
    def topic_path(self, project, topic):
        return f"projects/{project}/topics/{topic}"

    def publish(self, topic, payload, **attributes):
        return SimpleNamespace(result=lambda timeout=None: "published")

    def close(self):
        pass


class _FakeBigQueryClient:
    def __init__(self):
        self.inserts = []

    def insert_rows_json(self, table, rows, row_ids=None):
        self.inserts.append((table, rows, row_ids))
        return []


def test_consumer_preserves_repeated_events_in_bronze(monkeypatch):
    subscriber = _FakeSubscriber([])
    publisher = _FakePublisher()

    pubsub_module = ModuleType("google.cloud.pubsub_v1")
    pubsub_module.SubscriberClient = lambda: subscriber
    pubsub_module.PublisherClient = lambda: publisher
    bigquery_module = ModuleType("google.cloud.bigquery")
    cloud_module = ModuleType("google.cloud")
    cloud_module.__path__ = []
    cloud_module.pubsub_v1 = pubsub_module
    cloud_module.bigquery = bigquery_module
    google_module = ModuleType("google")
    google_module.__path__ = []
    google_module.cloud = cloud_module
    monkeypatch.setitem(sys.modules, "google", google_module)
    monkeypatch.setitem(sys.modules, "google.cloud", cloud_module)
    monkeypatch.setitem(sys.modules, "google.cloud.pubsub_v1", pubsub_module)
    monkeypatch.setitem(sys.modules, "google.cloud.bigquery", bigquery_module)

    event = Event(
        event_id="event-repetido",
        event_type="nova_medicao",
        produced_at=datetime.now(timezone.utc).isoformat(),
        id_municipio="3550308",
        ano=2025,
        rede="3",
        serie=2,
        valor=61.5,
    )
    payload = event.to_bytes()
    subscriber.messages = [
        SimpleNamespace(ack_id="ack-1", message=SimpleNamespace(message_id="m1", data=payload)),
        SimpleNamespace(ack_id="ack-2", message=SimpleNamespace(message_id="m2", data=payload)),
    ]

    import pipeline.ingestion.stream_consumer as consumer
    importlib.reload(consumer)

    settings = Settings(
        project_id="project-test",
        region="southamerica-east1",
        bq_location="US",
        bucket="bucket-test",
        topic="events",
        subscription="events-sub",
        alert_webhook=None,
        max_query_bytes_billed=1000,
        max_silver_bytes_billed=2000,
        max_batch_bytes_billed=2000,
        dlq_topic="events-dlq",
        config={"datasets": {"bronze": "bronze"}},
    )
    bq = _FakeBigQueryClient()

    result = consumer.consume_batch(settings, bq, max_messages=2)

    assert result["received"] == 2
    assert result["valid"] == 2
    assert len(bq.inserts) == 1
    table, rows, row_ids = bq.inserts[0]
    assert table == "project-test.bronze.eventos_stream"
    assert [row["event_id"] for row in rows] == ["event-repetido", "event-repetido"]
    assert row_ids is None
    assert subscriber.acked == ["ack-1", "ack-2"]


def test_consumer_routes_future_timestamp_to_invalid_table_and_dlq(monkeypatch):
    from datetime import timedelta

    subscriber = _FakeSubscriber([])
    publisher = _FakePublisher()

    pubsub_module = ModuleType("google.cloud.pubsub_v1")
    pubsub_module.SubscriberClient = lambda: subscriber
    pubsub_module.PublisherClient = lambda: publisher
    bigquery_module = ModuleType("google.cloud.bigquery")
    cloud_module = ModuleType("google.cloud")
    cloud_module.__path__ = []
    cloud_module.pubsub_v1 = pubsub_module
    cloud_module.bigquery = bigquery_module
    google_module = ModuleType("google")
    google_module.__path__ = []
    google_module.cloud = cloud_module
    monkeypatch.setitem(sys.modules, "google", google_module)
    monkeypatch.setitem(sys.modules, "google.cloud", cloud_module)
    monkeypatch.setitem(sys.modules, "google.cloud.pubsub_v1", pubsub_module)
    monkeypatch.setitem(sys.modules, "google.cloud.bigquery", bigquery_module)

    event = Event(
        event_id="future-event",
        event_type="nova_medicao",
        produced_at=(datetime.now(timezone.utc) + timedelta(hours=1)).isoformat(),
        id_municipio="3550308",
        ano=2025,
        rede="5",
        serie=2,
        valor=61.5,
    )
    payload = event.to_bytes()
    subscriber.messages = [
        SimpleNamespace(
            ack_id="ack-future",
            message=SimpleNamespace(message_id="message-future", data=payload),
        )
    ]

    import pipeline.ingestion.stream_consumer as consumer
    importlib.reload(consumer)

    settings = Settings(
        project_id="project-test",
        region="southamerica-east1",
        bq_location="US",
        bucket="bucket-test",
        topic="events",
        subscription="events-sub",
        alert_webhook=None,
        max_query_bytes_billed=1000,
        max_silver_bytes_billed=2000,
        max_batch_bytes_billed=2000,
        dlq_topic="events-dlq",
        config={"datasets": {"bronze": "bronze"}},
    )
    bq = _FakeBigQueryClient()

    result = consumer.consume_batch(settings, bq, max_messages=1)

    assert result["valid"] == 0
    assert result["invalid"] == 1
    assert bq.inserts[0][0] == "project-test.bronze.eventos_invalidos"
    assert "futuro" in bq.inserts[0][1][0]["error"]
    assert subscriber.acked == ["ack-future"]
