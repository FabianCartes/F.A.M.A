"""Public CSV preparation commands on native Windows."""
import os
from pathlib import Path
import subprocess
import sys

import pytest


@pytest.mark.skipif(os.name != "nt", reason="Requiere Windows nativo")
@pytest.mark.parametrize(("module", "options"), [
    ("training.prepare_dataset", ["--dataset", "AvesChilenas", "--versions-dir", "."]),
    ("training.prepare_engine_data", []),
])
def test_csv_command_explains_windows_limit(module, options, tmp_path):
    result = subprocess.run(
        [sys.executable, "-m", module, "--index-csv", str(tmp_path / "metadata.csv"),
         "--raw-root", str(tmp_path), *options],
        cwd=Path(__file__).resolve().parents[1],
        env=dict(os.environ, PYTHONIOENCODING="utf-8"),
        capture_output=True, text=True, encoding="utf-8", timeout=90,
    )
    assert result.returncode == 2, result.stderr
    assert "requieren Linux" in result.stderr
    assert "particiones" in result.stderr
    assert "Traceback" not in result.stderr
    assert not list(tmp_path.iterdir())
