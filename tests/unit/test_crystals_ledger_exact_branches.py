from __future__ import annotations

import hashlib
import importlib
import json
from pathlib import Path

import pytest


@pytest.fixture()
def ledger_mod():
    return importlib.import_module("wonderland.crystals.ledger")


def test_ledger_head_commits_and_lineage_verification(ledger_mod, tmp_path: Path):
    ledger = ledger_mod.CrystalLedger(tmp_path)
    assert ledger.get_head() == ""
    assert ledger.verify_lineage() is True

    h1 = ledger.commit_attestation("spark-trixie-01", {"passed": True})
    assert ledger.get_head() == h1
    assert (ledger.commits_dir / h1).exists()

    h2 = ledger.commit_spark_lifecycle("spark-trixie-01", "boot", {"vcpu": 4})
    assert ledger.get_head() == h2
    assert ledger.verify_lineage() is True


def test_ledger_verify_detects_missing_commit_hash_and_object_errors(ledger_mod, tmp_path: Path):
    ledger = ledger_mod.CrystalLedger(tmp_path)
    c1 = ledger.commit_attestation("spark-trixie-01", {"passed": True})
    c2 = ledger.commit_spark_lifecycle("spark-trixie-01", "stop", {"rc": 0})
    assert c1 != c2

    # Missing commit node
    missing_hash = "b" * 64
    assert ledger.verify_lineage(missing_hash) is False

    # Tampered commit node content (commit hash mismatch)
    tampered_path = ledger.commits_dir / c2
    tampered_path.write_bytes(b'{"tampered": true}')
    assert ledger.verify_lineage(c2) is False

    # Valid commit pointing to a missing object hash
    missing_obj = "c" * 64
    dangling_obj_commit = {
        "parent": c1,
        "object_hash": missing_obj,
        "spark_id": "spark-trixie-01",
        "type": "security_attestation",
        "metadata": {},
        "message": "dangling obj",
    }
    raw_dangling = json.dumps(dangling_obj_commit, sort_keys=True).encode("utf-8")
    hash_dangling = hashlib.sha256(raw_dangling).hexdigest()
    (ledger.commits_dir / hash_dangling).write_bytes(raw_dangling)
    assert ledger.verify_lineage(hash_dangling) is False

    # Valid commit pointing to a corrupted object payload (object hash mismatch)
    obj_bytes = b'{"original": 1}'
    obj_hash = hashlib.sha256(obj_bytes).hexdigest()
    obj_file = ledger.objects_dir / obj_hash[:2] / obj_hash[2:]
    obj_file.parent.mkdir(parents=True, exist_ok=True)
    obj_file.write_bytes(b'{"original": 2}')

    bad_obj_commit = {
        "parent": c1,
        "object_hash": obj_hash,
        "spark_id": "spark-trixie-01",
        "type": "security_attestation",
        "metadata": {},
        "message": "bad obj hash",
    }
    raw_bad_obj = json.dumps(bad_obj_commit, sort_keys=True).encode("utf-8")
    hash_bad_obj = hashlib.sha256(raw_bad_obj).hexdigest()
    (ledger.commits_dir / hash_bad_obj).write_bytes(raw_bad_obj)
    assert ledger.verify_lineage(hash_bad_obj) is False

    # Cyclic commit lineage (commit points to itself as parent)
    cyclic_commit = {
        "parent": None,
        "object_hash": None,
        "spark_id": "spark-trixie-01",
        "type": "lineage_cycle_test",
        "metadata": {},
        "message": "cyclic self-parent",
    }
    seed_hash = hashlib.sha256(
        json.dumps(cyclic_commit, sort_keys=True).encode("utf-8")
    ).hexdigest()
    cyclic_commit["parent"] = seed_hash
    raw_cyclic = json.dumps(cyclic_commit, sort_keys=True).encode("utf-8")
    cycle_hash = hashlib.sha256(raw_cyclic).hexdigest()
    cyclic_commit["parent"] = cycle_hash
    raw_cyclic = json.dumps(cyclic_commit, sort_keys=True).encode("utf-8")
    cycle_hash = hashlib.sha256(raw_cyclic).hexdigest()
    (ledger.commits_dir / cycle_hash).write_bytes(raw_cyclic)
    assert ledger.verify_lineage(cycle_hash) is False
