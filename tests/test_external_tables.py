import pytest

from pipeline.ingestion.external_tables import (
    find_latest_common_run,
    validate_storage_bigquery_location,
)


def test_external_tables_choose_latest_complete_snapshot_and_keep_old_history():
    objects = {
        "alunos": [
            ("bronze/alunos/ingestion_date=2026-12-20/run_id=old/a.parquet", 10),
            ("bronze/alunos/ingestion_date=2026-12-26/run_id=new/a.parquet", 20),
        ],
        "municipio": [
            ("bronze/municipio/ingestion_date=2026-12-20/run_id=old/a.parquet", 5),
            ("bronze/municipio/ingestion_date=2026-12-26/run_id=new/a.parquet", 8),
        ],
    }
    run_id, manifest = find_latest_common_run(objects, "bucket-teste")
    assert run_id == "new"
    assert manifest["alunos"].total_bytes == 20
    assert manifest["alunos"].uris == (
        "gs://bucket-teste/bronze/alunos/ingestion_date=2026-12-26/run_id=new/a.parquet",
    )


def test_external_tables_fail_if_no_common_run():
    objects = {
        "alunos": [("bronze/alunos/ingestion_date=2026-12-20/run_id=a/a.parquet", 1)],
        "municipio": [("bronze/municipio/ingestion_date=2026-12-21/run_id=b/a.parquet", 1)],
    }
    with pytest.raises(RuntimeError, match="(?i)nao existe um run_id completo"):
        find_latest_common_run(objects, "bucket-teste")


def test_gcs_and_bigquery_locations_must_match():
    validate_storage_bigquery_location("US", "us")
    with pytest.raises(RuntimeError, match="Localizações incompatíveis"):
        validate_storage_bigquery_location("SOUTHAMERICA-EAST1", "US")
