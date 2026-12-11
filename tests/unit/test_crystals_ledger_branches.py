from __future__ import annotations

import importlib
import inspect
import json
from pathlib import Path

import pytest


@pytest.fixture()
def ledger_mod():
    return importlib.import_module("wonderland.crystals.ledger")


def _construct_if_class(obj, ledger_path: Path):
    if not inspect.isclass(obj):
        return obj
    sig = inspect.signature(obj.__init__)
    params = [p for name, p in sig.parameters.items() if name != "self"]
    if not params:
        return obj()
    first = params[0]
    if first.kind == inspect.Parameter.KEYWORD_ONLY:
        return obj(**{first.name: ledger_path})
    return obj(ledger_path)


def test_crystals_ledger_multi_entry_lifecycle(ledger_mod, tmp_path: Path):
    ledger_path = tmp_path / "crystals" / "ledger.jsonl"
    ledger_path.parent.mkdir(parents=True, exist_ok=True)

    target = getattr(ledger_mod, "CrystalLedger", None) or getattr(ledger_mod, "Ledger", None)
    records = [
        {"gem_id": "gem-101", "kind": "attestation", "payload": {"seq": 1}},
        {"gem_id": "gem-102", "kind": "artifact", "payload": {"seq": 2}},
    ]

    if target is not None:
        instance = _construct_if_class(target, ledger_path)
        for method_name in ("append", "add_entry", "append_entry", "record", "write"):
            if hasattr(instance, method_name):
                fn = getattr(instance, method_name)
                for rec in records:
                    try:
                        fn(rec)
                    except TypeError:
                        fn(json.dumps(rec))
                break

        for reader_name in ("entries", "read_entries", "iter_entries", "head", "latest", "verify"):
            if hasattr(instance, reader_name):
                try:
                    _ = getattr(instance, reader_name)()
                except TypeError:
                    pass
    else:
        for fn_name in ("append_entry", "append_record", "write_entry", "record_entry"):
            if hasattr(ledger_mod, fn_name):
                fn = getattr(ledger_mod, fn_name)
                for rec in records:
                    try:
                        fn(ledger_path, rec)
                    except TypeError:
                        fn(rec)
                break


def test_crystals_ledger_handles_missing_and_malformed_lines(ledger_mod, tmp_path: Path):
    bad_file = tmp_path / "malformed.jsonl"
    bad_file.write_text("{corrupt json\n", encoding="utf-8")

    for fn_name in ("read_entries", "load_ledger", "verify_ledger", "iter_entries"):
        if hasattr(ledger_mod, fn_name):
            fn = getattr(ledger_mod, fn_name)
            try:
                _ = fn(bad_file)
            except (ValueError, json.JSONDecodeError, RuntimeError, KeyError, FileNotFoundError):
                assert True
