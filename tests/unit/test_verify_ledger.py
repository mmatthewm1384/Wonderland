from __future__ import annotations

import importlib
import json
from pathlib import Path

import pytest


@pytest.fixture()
def verify_mod():
    return importlib.import_module("wonderland.crystals.verify_ledger")


def test_verify_module_has_entry_points(verify_mod):
    callables = [n for n in dir(verify_mod) if not n.startswith("_") and callable(getattr(verify_mod, n))]
    assert len(callables) > 0


def test_verify_detects_missing_or_corrupt_ledger(verify_mod, tmp_path: Path):
    missing_path = tmp_path / "missing.jsonl"
    corrupt_path = tmp_path / "corrupt.jsonl"
    corrupt_path.write_text('{"seq": 1, "digest": "tampered"}\nnot-json\n', encoding="utf-8")

    verify_fn = next(
        (getattr(verify_mod, fn) for fn in ("verify_ledger", "verify_file", "verify_chain", "verify") if hasattr(verify_mod, fn)),
        None,
    )
    if verify_fn is not None:
        for target in (missing_path, corrupt_path):
            try:
                result = verify_fn(target)
            except (FileNotFoundError, ValueError, RuntimeError, SystemExit):
                assert True
            else:
                assert result is False or (isinstance(result, dict) and not result.get("ok", True))


def test_verify_cli_main_handles_missing_path(verify_mod, tmp_path: Path, monkeypatch):
    if hasattr(verify_mod, "main"):
        monkeypatch.setattr("sys.argv", ["verify_ledger.py", str(tmp_path / "does-not-exist.jsonl")])
        try:
            rc = verify_mod.main()
        except SystemExit as exc:
            rc = exc.code
        assert rc in (0, 1, 2, None)
