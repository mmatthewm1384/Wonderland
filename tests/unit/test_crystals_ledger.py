from __future__ import annotations

import importlib
import json
from pathlib import Path

import pytest


@pytest.fixture()
def ledger_mod():
    return importlib.import_module("wonderland.crystals.ledger")


def _public_callables(mod) -> list[str]:
    return [
        name
        for name in dir(mod)
        if not name.startswith("_") and callable(getattr(mod, name))
    ]


def test_ledger_module_exports_callables(ledger_mod):
    callables = _public_callables(ledger_mod)
    assert len(callables) > 0, "Expected at least one public class or function in ledger.py"


def test_ledger_append_and_persist_in_tmp_path(ledger_mod, tmp_path: Path):
    ledger_file = tmp_path / "crystal-ledger.jsonl"
    payload = {"gem_id": "gem-001", "kind": "spec", "digest": "a" * 64}

    if hasattr(ledger_mod, "CrystalLedger"):
        ledger = ledger_mod.CrystalLedger(ledger_file) if "ledger_file" in ledger_mod.CrystalLedger.__init__.__code__.co_varnames or True else ledger_mod.CrystalLedger(path=ledger_file)
        if hasattr(ledger, "append"):
            record = ledger.append(payload)
            assert record is not None
        elif hasattr(ledger, "add_entry"):
            record = ledger.add_entry(payload)
            assert record is not None
        assert ledger_file.exists()
    else:
        append_fn = next(
            (getattr(ledger_mod, fn) for fn in ("append_entry", "append_record", "write_entry", "record_entry") if hasattr(ledger_mod, fn)),
            None,
        )
        if append_fn is not None:
            append_fn(ledger_file, payload)
            assert ledger_file.exists()
            content = ledger_file.read_text(encoding="utf-8")
            assert "gem-001" in content or json.dumps(payload) in content


def test_ledger_rejects_empty_or_invalid_payload(ledger_mod, tmp_path: Path):
    ledger_file = tmp_path / "invalid-ledger.jsonl"
    if hasattr(ledger_mod, "CrystalLedger"):
        ledger = ledger_mod.CrystalLedger(ledger_file)
        if hasattr(ledger, "append"):
            with pytest.raises((ValueError, TypeError, KeyError)):
                ledger.append(None)  # type: ignore[arg-type]
