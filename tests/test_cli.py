from __future__ import annotations

import pytest

from pipeline.run import main


def test_cli_help_exposes_cost_safe_batch_plan(capsys: pytest.CaptureFixture[str]) -> None:
    with pytest.raises(SystemExit) as exc_info:
        main(["--help"])

    assert exc_info.value.code == 0
    output = capsys.readouterr().out
    assert "plan-batch" in output
    assert "sem exportar dados" in output
