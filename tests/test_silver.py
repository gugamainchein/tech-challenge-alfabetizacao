from pipeline.silver import (
    SQL_DIR, aprovado, comandos, gravar_resultados, limpar_backups, linhas_entrada_sql, linhas_saida_sql, referencias_sql
)

VALORES = {
    "projeto": "p", "bronze": "bronze", "silver_work": "silver_work", "silver": "silver",
    "gold": "gold", "ops": "ops", "run_id": "r", "versao": "v", "tabela": "uf",
    "join_minimo": 0.98, "cobertura_minima": 0.95,
}


def test_every_placeholder_is_filled():
    for arquivo in SQL_DIR.glob("*.sql"):
        for sql in comandos(arquivo.read_text(encoding="utf-8"), VALORES):
            for nome in VALORES:
                assert "{" + nome + "}" not in sql, arquivo.name


def test_rule_approval():
    regra = {"valor": None, "minimo": 0.98, "maximo": 1.0}
    assert not aprovado(regra)  # sem linhas para medir reprova
    assert aprovado({**regra, "valor": 1.0})
    assert not aprovado({**regra, "valor": 0.97})
    assert aprovado({"valor": 628, "minimo": None, "maximo": None})


def test_metas_long_preserves_the_proven_business_grain():
    sql = (SQL_DIR / "08_metas_long.sql").read_text(encoding="utf-8")
    assert "serie, rede, tabela_origem" in sql
    assert "ORDER BY ano_referencia DESC, nivel_alfabetizacao DESC" in sql
    # nivel_alfabetizacao is selected as a representative threshold, not a row grain.
    assert "sigla_uf, rede, nivel_alfabetizacao" not in sql


def test_metas_long_quality_check_uses_the_same_business_grain():
    sql = (SQL_DIR / "qualidade.sql").read_text(encoding="utf-8")
    assert (
        "STRUCT(nivel_geografico, ano, id_municipio, sigla_uf, serie, rede, tabela_origem)"
        in sql
    )


def test_integrated_indicators_keep_observed_brazil_results():
    sql = (SQL_DIR / "10_indicadores_integrados.sql").read_text(encoding="utf-8")
    assert "SELECT 'brasil', ano" in sql
    assert "CAST(taxa_alfabetizacao AS FLOAT64), 'meta_alfabetizacao_brasil'" in sql



def test_metas_long_is_sent_as_one_complete_query():
    sql = (SQL_DIR / "08_metas_long.sql").read_text(encoding="utf-8")
    statements = comandos(sql, VALORES)
    assert len(statements) == 1
    assert statements[0].lstrip().startswith("-- Junta")
    assert "QUALIFY ROW_NUMBER() OVER" in statements[0]
    assert statements[0].rstrip().endswith(") = 1")


def test_statement_splitter_ignores_semicolons_in_comments_and_strings():
    sql = """-- comentário com ; no meio
SELECT ';' AS texto;
/* comentário ; em bloco */
SELECT 2;
"""
    statements = comandos(sql, VALORES)
    assert len(statements) == 2
    assert "SELECT ';' AS texto" in statements[0]
    assert "SELECT 2" in statements[1]


def test_sql_row_metrics_use_metadata_without_extra_count_queries():
    class Table:
        def __init__(self, num_rows):
            self.num_rows = num_rows

    class Client:
        tables = {
            "p.bronze.alunos": 100,
            "p.silver_work.dicionario": 5,
            "p.silver_work.alunos": 98,
        }

        def get_table(self, name):
            return Table(self.tables[name])

    sql = """CREATE OR REPLACE TABLE `p.silver_work.alunos` AS
    SELECT a.* FROM `p.bronze.alunos` AS a
    LEFT JOIN `p.silver_work.dicionario` AS d ON d.codigo = a.serie;"""
    client = Client()
    assert referencias_sql(sql) == ["p.bronze.alunos", "p.silver_work.dicionario"]
    assert linhas_entrada_sql(client, sql) == 105
    assert linhas_saida_sql(client, sql) == 98


def test_quality_results_point_to_the_actual_bronze_stream_source():
    class Client:
        rows = None

        def insert_rows_json(self, _table, rows):
            self.rows = rows
            return []

    class Settings:
        project_id = "p"
        config = {"datasets": {"bronze": "bronze", "silver_work": "silver_work"}}

        @staticmethod
        def table(layer, name):
            return f"p.{layer}.{name}"

    client = Client()
    rules = [
        {"regra": "event_id_nulo", "tabela": "eventos_stream", "severidade": "bloqueante",
         "passou": True, "valor": 0.0, "minimo": None, "maximo": 0.0},
        {"regra": "duplicidade", "tabela": "alunos", "severidade": "bloqueante",
         "passou": True, "valor": 0.0, "minimo": None, "maximo": 0.0},
    ]
    gravar_resultados(client, Settings(), "run-test", rules)
    assert client.rows[0]["table_name"] == "p.bronze.eventos_stream"
    assert client.rows[1]["table_name"] == "p.silver_work.alunos"


def test_failed_rollback_preserves_backups_for_manual_recovery():
    class Client:
        deleted = []

        def delete_table(self, table, not_found_ok=True):
            self.deleted.append((table, not_found_ok))

    client = Client()
    backups = {"alunos": "p.silver_work.__backup_run_alunos"}
    limpar_backups(client, backups, preservar=True)
    assert client.deleted == []

    limpar_backups(client, backups, preservar=False)
    assert client.deleted == [("p.silver_work.__backup_run_alunos", True)]
