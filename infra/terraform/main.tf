terraform {
  required_version = ">= 1.9"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

locals {
  labels = {
    projeto  = "tech-challenge-alfabetizacao"
    ambiente = var.env
  }
}

resource "google_storage_bucket" "lake" {
  name                        = var.bucket_name
  location                    = var.bq_location
  uniform_bucket_level_access = true
  labels                      = local.labels

  lifecycle_rule {
    condition { age = 90 }
    action {
      type          = "SetStorageClass"
      storage_class = "NEARLINE"
    }
  }
}

resource "google_bigquery_dataset" "layers" {
  for_each   = toset(["bronze", "silver", "silver_work", "gold", "ops"])
  dataset_id = each.key
  location   = var.bq_location
  labels     = local.labels

  # A área temporária não deve acumular tabelas de execuções antigas.
  default_table_expiration_ms = each.key == "silver_work" ? 604800000 : null
}

resource "google_pubsub_topic" "eventos" {
  name   = "alfabetizacao-eventos"
  labels = local.labels
}

resource "google_pubsub_topic" "dlq" {
  name   = "alfabetizacao-eventos-dlq"
  labels = local.labels
}

resource "google_pubsub_subscription" "eventos" {
  name                       = "alfabetizacao-eventos-sub"
  topic                      = google_pubsub_topic.eventos.id
  ack_deadline_seconds       = 60
  message_retention_duration = "604800s"
  labels                     = local.labels

  dead_letter_policy {
    dead_letter_topic     = google_pubsub_topic.dlq.id
    max_delivery_attempts = 5
  }
}

# TODO log-based metric + alert policy de falha
# TODO budget alert (precisa do billing account)
# TODO Cloud Run Job + Workflows + Scheduler


# --- INCLUSÃO (STREAMING & OBSERVABILIDADE) ---
resource "google_bigquery_table" "eventos_stream" {
  dataset_id = google_bigquery_dataset.layers["bronze"].dataset_id
  table_id   = "eventos_stream"
  labels     = local.labels
  depends_on = [google_bigquery_dataset.layers]

  schema = jsonencode([
    { name = "event_id", type = "STRING", mode = "REQUIRED" },
    { name = "event_type", type = "STRING", mode = "REQUIRED" },
    { name = "produced_at", type = "TIMESTAMP", mode = "NULLABLE" },
    { name = "id_municipio", type = "STRING", mode = "NULLABLE" },
    { name = "ano", type = "INTEGER", mode = "NULLABLE" },
    { name = "rede", type = "STRING", mode = "NULLABLE" },
    { name = "serie", type = "INTEGER", mode = "NULLABLE" },
    { name = "valor", type = "FLOAT", mode = "NULLABLE" },
    { name = "origem", type = "STRING", mode = "NULLABLE" },
    { name = "latency_ms", type = "FLOAT", mode = "NULLABLE" },
    { name = "ingested_at", type = "TIMESTAMP", mode = "NULLABLE" }
  ])
}

resource "google_bigquery_table" "eventos_invalidos" {
  dataset_id = google_bigquery_dataset.layers["bronze"].dataset_id
  table_id   = "eventos_invalidos"
  labels     = local.labels
  depends_on = [google_bigquery_dataset.layers]

  schema = jsonencode([
    { name = "message_id", type = "STRING", mode = "NULLABLE" },
    { name = "payload", type = "STRING", mode = "NULLABLE" },
    { name = "error", type = "STRING", mode = "NULLABLE" },
    { name = "ingested_at", type = "TIMESTAMP", mode = "NULLABLE" }
  ])
}

resource "google_bigquery_table" "pipeline_runs" {
  dataset_id = google_bigquery_dataset.layers["ops"].dataset_id
  table_id   = "pipeline_runs"
  labels     = local.labels
  depends_on = [google_bigquery_dataset.layers]

  schema = jsonencode([
    { name = "run_id", type = "STRING", mode = "REQUIRED" },
    { name = "pipeline", type = "STRING", mode = "REQUIRED" },
    { name = "step", type = "STRING", mode = "REQUIRED" },
    { name = "started_at", type = "TIMESTAMP", mode = "REQUIRED" },
    { name = "duration_s", type = "FLOAT", mode = "NULLABLE" },
    { name = "status", type = "STRING", mode = "REQUIRED" },
    { name = "error", type = "STRING", mode = "NULLABLE" },
    { name = "rows_in", type = "INTEGER", mode = "NULLABLE" },
    { name = "rows_out", type = "INTEGER", mode = "NULLABLE" },
    { name = "bytes_processed", type = "INTEGER", mode = "NULLABLE" },
    { name = "latency_ms", type = "FLOAT", mode = "NULLABLE" }
  ])
}
# --- FIM INCLUSÃO (STREAMING & OBSERVABILIDADE) ---

resource "google_bigquery_table" "dq_results" {
  dataset_id = google_bigquery_dataset.layers["ops"].dataset_id
  table_id   = "dq_results"
  labels     = local.labels
  depends_on = [google_bigquery_dataset.layers]

  schema = jsonencode([
    { name = "run_id", type = "STRING", mode = "REQUIRED" },
    { name = "layer", type = "STRING", mode = "REQUIRED" },
    { name = "checked_at", type = "TIMESTAMP", mode = "REQUIRED" },
    { name = "check_name", type = "STRING", mode = "REQUIRED" },
    { name = "table_name", type = "STRING", mode = "REQUIRED" },
    { name = "severity", type = "STRING", mode = "REQUIRED" },
    { name = "passed", type = "BOOL", mode = "REQUIRED" },
    { name = "metric_value", type = "FLOAT", mode = "NULLABLE" },
    { name = "min_value", type = "FLOAT", mode = "NULLABLE" },
    { name = "max_value", type = "FLOAT", mode = "NULLABLE" },
    { name = "error", type = "STRING", mode = "NULLABLE" }
  ])
}
