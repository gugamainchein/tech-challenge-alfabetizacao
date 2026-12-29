from __future__ import annotations

import re
from pathlib import Path
from types import SimpleNamespace

import pytest

import pipeline.silver as silver

VALORES = {
    "projeto": "project-test",
    "bronze": "bronze",
    "silver": "silver",
    "silver_work": "silver_work",
    "gold": "gold",
    "ops": "ops",
    "run_id": "test-run",
    "versao": "2.0.6",
    "tabela": "alunos",
    "join_minimo": 0.98,
    "profile_match_min": 0.50,
    "microdata_official_match_min": 0.98,
    "cobertura_minima": 0.95,
}


def _rules(sql: str) -> set[tuple[str, str, str]]:
    pattern = re.compile(
        r"\bSTRUCT(?:<[^>]*>)?\s*\(\s*'([^']+)'\s*,\s*'([^']+)'\s*,\s*'([^']+)'",
        re.DOTALL,
    )
    return set(pattern.findall(sql))


def test_quality_sql_contains_the_full_reviewed_rule_set():
    sql = (silver.SQL_DIR / "qualidade.sql").read_text(encoding="utf-8")
    rules = _rules(sql)
    assert len(rules) == 135
    assert sum(severity == "bloqueante" for _, _, severity in rules) == 110
    assert sum(severity == "informativa" for _, _, severity in rules) == 25


def test_students_restore_missingness_and_weight_checks_separately():
    sql = (silver.SQL_DIR / "qualidade.sql").read_text(encoding="utf-8")
    rules = _rules(sql)
    expected = {
        ("serie_ausente", "alunos", "informativa"),
        ("nulos.presenca", "alunos", "informativa"),
        ("nulos.preenchimento_caderno", "alunos", "informativa"),
        ("nulos.peso_aluno", "alunos", "informativa"),
        ("peso_amostral_nao_positivo", "alunos", "bloqueante"),
    }
    assert expected <= rules
    assert "SAFE_DIVIDE(COUNTIF(peso_aluno IS NULL), COUNT(*)) AS peso_nulo" in sql
    assert "peso_aluno IS NOT NULL AND (peso_aluno <= 0" in sql
    assert "COUNTIF(peso_aluno IS NULL OR peso_aluno <= 0)" not in sql



def test_non_positive_sample_weights_are_blocking_but_null_weights_are_informative():
    sql = (silver.SQL_DIR / "qualidade.sql").read_text(encoding="utf-8")
    rules = _rules(sql)
    assert ("peso_amostral_nao_positivo", "alunos", "bloqueante") in rules
    assert ("nulos.peso_aluno", "alunos", "informativa") in rules
    assert "CAST(0 AS FLOAT64))" in sql


def test_municipal_coverage_threshold_is_configurable():
    import yaml
    root = silver.SQL_DIR.parents[1]
    config = yaml.safe_load((root / "config" / "pipeline.yaml").read_text(encoding="utf-8"))
    assert config["quality"]["coverage_minimum"] == 0.95

def test_natural_keys_are_reported_per_column_for_each_official_table():
    rules = _rules((silver.SQL_DIR / "qualidade.sql").read_text(encoding="utf-8"))
    expected = {
        ("nulos_chave.ano", "municipio", "bloqueante"),
        ("nulos_chave.id_municipio", "municipio", "bloqueante"),
        ("nulos_chave.serie", "municipio", "bloqueante"),
        ("nulos_chave.rede", "municipio", "bloqueante"),
        ("nulos_chave.ano", "uf", "bloqueante"),
        ("nulos_chave.sigla_uf", "uf", "bloqueante"),
        ("nulos_chave.ano", "meta_alfabetizacao_brasil", "bloqueante"),
        ("nulos_chave.ano", "meta_alfabetizacao_uf", "bloqueante"),
        ("nulos_chave.id_municipio", "meta_alfabetizacao_municipio", "bloqueante"),
    }
    assert expected <= rules


def test_dictionary_required_fields_are_checked_individually():
    rules = _rules((silver.SQL_DIR / "qualidade.sql").read_text(encoding="utf-8"))
    for field in ("tabela_referencia", "coluna", "codigo", "descricao"):
        assert (f"nulos.{field}", "dicionario", "bloqueante") in rules


def test_long_metas_and_student_profile_validate_dimensions_and_numeric_values():
    sql = (silver.SQL_DIR / "qualidade.sql").read_text(encoding="utf-8")
    rules = _rules(sql)
    assert ("nivel_geografico_invalido", "metas_long", "bloqueante") in rules
    assert ("serie_ausente", "metas_long", "bloqueante") in rules
    assert ("tabela_origem_ausente", "metas_long", "bloqueante") in rules
    assert ("chaves_nulas", "perfil_alunos_geografia", "bloqueante") in rules
    assert ("peso_total_nao_positivo", "perfil_alunos_geografia", "bloqueante") in rules
    assert ("proficiencia_media_invalida", "perfil_alunos_geografia", "bloqueante") in rules
    assert "IS_NAN(proficiencia_media_ponderada_microdados)" in sql
    assert "IS_INF(proficiencia_media_ponderada_microdados)" in sql


def test_microdata_recalculation_and_comparison_have_integrity_checks():
    rules = _rules((silver.SQL_DIR / "qualidade.sql").read_text(encoding="utf-8"))
    assert ("chaves_nulas", "indicador_microdados_municipio", "bloqueante") in rules
    assert ("duplicidade", "indicador_microdados_municipio", "bloqueante") in rules
    assert ("peso_total_nao_positivo", "indicador_microdados_municipio", "bloqueante") in rules
    assert ("volume_minimo", "validacao_microdados", "informativa") in rules


def test_join_rates_and_eligible_municipal_volume_are_checked():
    rules = _rules((silver.SQL_DIR / "qualidade.sql").read_text(encoding="utf-8"))
    for name in (
        "match_resultado_meta_municipio_2024_2030",
        "cobertura_minima_meta_municipio",
        "volume_resultados_com_cobertura_meta_municipio",
        "match_resultado_meta_uf_2024_2030",
        "match_resultado_meta_brasil_2024_2030",
        "match_resultado_perfil_microdados",
    ):
        assert any(rule == name for rule, table, _ in rules)


def test_streaming_validates_real_latency_against_produced_and_ingested_timestamps():
    sql = (silver.SQL_DIR / "qualidade.sql").read_text(encoding="utf-8")
    rules = _rules(sql)
    assert ("latencia_divergente", "eventos_stream", "bloqueante") in rules
    assert ("latencia_divergente", "eventos_stream_deduplicados", "bloqueante") in rules
    assert "TIMESTAMP_DIFF(ingested_at, produced_at, MILLISECOND) - latency_ms" in sql
    assert "IS_NAN(latency_ms) OR IS_INF(latency_ms)" in sql
    assert ("volume_informativo", "eventos_stream", "informativa") in rules
    assert ("volume_informativo", "eventos_stream_deduplicados", "informativa") in rules


@pytest.mark.parametrize(
    "filename",
    [
        "01_dicionario.sql",
        "02_alunos.sql",
        "03_municipio.sql",
        "04_uf.sql",
        "05_meta_brasil.sql",
        "06_meta_uf.sql",
        "07_meta_municipio.sql",
        "08_metas_long.sql",
        "09_perfil_alunos_geografia.sql",
        "10_indicadores_integrados.sql",
        "11_indicador_microdados_municipio.sql",
        "12_validacao_microdados.sql",
        "13_eventos_stream_deduplicados.sql",
    ],
)
def test_each_transformation_is_one_complete_statement_and_targets_silver_work(filename):
    path = silver.SQL_DIR / filename
    statements = silver.comandos(path.read_text(encoding="utf-8"), VALORES)
    assert len(statements) == 1, filename
    assert "CREATE OR REPLACE TABLE `project-test.silver_work." in statements[0], filename


def test_quality_gate_persists_failure_and_stops_before_publication(monkeypatch, tmp_path):
    class Tracker:
        def step(self, _name):
            class Step:
                def __enter__(self):
                    return {}

                def __exit__(self, *_args):
                    return False
            return Step()

    class Settings:
        project_id = "project-test"
        bq_location = "US"
        max_query_bytes_billed = 1000
        max_silver_bytes_billed = 2000
        config = {
            "datasets": {
                "bronze": "bronze", "silver": "silver", "silver_work": "silver_work",
                "gold": "gold", "ops": "ops",
            },
            "quality": {"join_match_min": 0.98},
        }

        @staticmethod
        def table(layer, name):
            return f"project-test.{layer}.{name}"

    class FakeExecutor:
        bytes = 0

        def __init__(self, _client, _settings):
            pass

        def rodar(self, sql):
            if "QUALITY_QUERY" in sql:
                return [{
                    "regra": "regra_teste", "tabela": "alunos", "severidade": "bloqueante",
                    "valor": 1.0, "minimo": None, "maximo": 0.0,
                }]
            return []

    class FakeClient:
        def copy_table(self, *_args, **_kwargs):
            raise AssertionError("nenhuma tabela poderia ser publicada")

    (tmp_path / "01_alunos.sql").write_text("SELECT 1;", encoding="utf-8")
    (tmp_path / "qualidade.sql").write_text("-- teste\nSELECT 'QUALITY_QUERY';", encoding="utf-8")
    (tmp_path / "volume.sql").write_text("SELECT 1;", encoding="utf-8")

    persisted = []
    reports = []
    monkeypatch.setattr(silver, "SQL_DIR", tmp_path)
    monkeypatch.setattr(silver, "Executor", FakeExecutor)
    monkeypatch.setattr(silver, "tabela_existe", lambda *_args: False)
    monkeypatch.setattr(silver, "gravar_resultados", lambda *_args: persisted.append(True))
    monkeypatch.setattr(silver, "salvar_relatorio", lambda _run, report: reports.append(report))

    with pytest.raises(silver.QualityGateError, match="regra_teste"):
        silver.run_silver(FakeClient(), Settings(), "quality-failure-test", Tracker())

    assert persisted == [True]
    assert reports and reports[0]["published"] is False
    assert reports[0]["blocking"]


def test_integrated_result_keys_include_series_and_geographic_level():
    sql = (silver.SQL_DIR / "qualidade.sql").read_text(encoding="utf-8")
    integrated = sql.split("-- integração: conteúdo", 1)[1].split("-- integração: taxa", 1)[0]
    assert "serie IS NULL OR TRIM(serie) = ''" in integrated
    assert "nivel_geografico IS NULL OR nivel_geografico NOT IN ('municipio', 'uf', 'brasil')" in integrated
    assert ("nulos_chave.serie", "indicadores_integrados", "bloqueante") in _rules(integrated)


def test_microdata_validation_checks_its_join_key_and_duplicates():
    rules = _rules((silver.SQL_DIR / "qualidade.sql").read_text(encoding="utf-8"))
    assert ("chaves_nulas", "validacao_microdados", "bloqueante") in rules
    assert ("duplicidade", "validacao_microdados", "bloqueante") in rules


def test_silver_work_dataset_has_seven_day_default_table_expiration():
    root = silver.SQL_DIR.parents[1]
    terraform = (root / "infra" / "terraform" / "main.tf").read_text(encoding="utf-8")
    assert 'default_table_expiration_ms = each.key == "silver_work" ? 604800000 : null' in terraform


def test_every_join_has_a_measured_match_rule_and_documented_threshold():
    sql = (silver.SQL_DIR / "qualidade.sql").read_text(encoding="utf-8")
    rules = _rules(sql)
    assert ("match_resultado_meta_municipio_2024_2030", "indicadores_integrados", "bloqueante") in rules
    assert ("match_resultado_meta_uf_2024_2030", "indicadores_integrados", "bloqueante") in rules
    assert ("match_resultado_meta_brasil_2024_2030", "indicadores_integrados", "bloqueante") in rules
    assert ("match_resultado_perfil_microdados", "indicadores_integrados", "bloqueante") in rules
    assert ("match_taxa_recalculada_resultado_oficial", "validacao_microdados", "bloqueante") in rules
    assert "{profile_match_min}" in sql
    assert "{microdata_official_match_min}" in sql


def test_profile_and_microdata_join_thresholds_match_configured_baseline():
    import yaml
    root = silver.SQL_DIR.parents[1]
    config = yaml.safe_load((root / "config" / "pipeline.yaml").read_text(encoding="utf-8"))
    assert config["quality"]["coverage_minimum"] == 0.95
    assert config["quality"]["profile_match_min"] == 0.50
    assert config["quality"]["microdata_official_match_min"] == 0.98


def test_non_finite_indicator_values_are_rejected():
    sql = (silver.SQL_DIR / "qualidade.sql").read_text(encoding="utf-8")
    assert "IS_NAN(resultado_alfabetizacao) OR IS_INF(resultado_alfabetizacao)" in sql


def test_quality_sql_renders_as_complete_queries_without_unresolved_parameters():
    sql = (silver.SQL_DIR / "qualidade.sql").read_text(encoding="utf-8")
    statements = silver.comandos(sql, VALORES)
    assert len(statements) == 16
    rendered = "\n".join(statements)
    assert not re.search(r"\{[a-zA-Z_][a-zA-Z0-9_]*\}", rendered)
    for statement in statements:
        without_comments = re.sub(r"(?m)^\s*--.*$", "", statement).lstrip()
        assert without_comments.startswith(("WITH", "SELECT"))


def test_previous_publication_volume_rule_is_a_single_complete_statement():
    sql = (silver.SQL_DIR / "volume.sql").read_text(encoding="utf-8")
    statements = silver.comandos(sql, VALORES)
    assert len(statements) == 1
    assert "volume_vs_publicacao_anterior" in statements[0]
    assert "0.95 AS minimo" in statements[0]


def test_quality_limits_use_the_configured_value_boundaries():
    assert silver.aprovado({"valor": 0.50, "minimo": 0.50, "maximo": 1.0})
    assert not silver.aprovado({"valor": 0.499, "minimo": 0.50, "maximo": 1.0})
    assert silver.aprovado({"valor": 0.98, "minimo": 0.98, "maximo": 1.0})
    assert not silver.aprovado({"valor": 1.01, "minimo": 0.98, "maximo": 1.0})


def test_all_13_transform_sql_files_are_byte_identical_to_gcp_validated_2_0_4():
    import hashlib
    import json
    root = silver.SQL_DIR.parents[1]
    baseline = json.loads((root / "tests" / "fixtures" / "transform_sql_sha256_2.0.4.json").read_text(encoding="utf-8"))
    current = {path.name: hashlib.sha256(path.read_bytes()).hexdigest()
               for path in silver.SQL_DIR.glob("[0-9]*.sql")}
    assert current == baseline
    assert len(current) == 13
