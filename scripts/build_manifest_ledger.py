#!/usr/bin/env python3
"""Rebuild /Users/Wonderland/wonderland/images/manifest-ledger.json on demand from local manifests and release receipts."""

from __future__ import annotations

import json
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path("/Users/Wonderland/wonderland")
LEDGER_PATH = ROOT / "images" / "manifest-ledger.json"


def build_ledger() -> dict:
    active_baselines = []
    golden_dir = ROOT / "images" / "debian-golden" / "out"
    for manifest_file in sorted(golden_dir.glob("*-custom-files.manifest.json")):
        base_id = manifest_file.name.replace("-custom-files.manifest.json", "")
        meta = json.loads(manifest_file.read_text(encoding="utf-8"))
        active_baselines.append(
            {
                "id": base_id,
                "status": "active",
                "kernel": meta.get("kernel", "6.12.118+deb13-arm64"),
                "rootfs_path": str(golden_dir / f"{base_id}.img"),
                "rootfs_sha256_file": str(golden_dir / f"{base_id}.img.sha256"),
                "tar_path": str(golden_dir / f"{base_id}.tar"),
                "tar_sha256_file": str(golden_dir / f"{base_id}.sha256"),
                "custom_manifest": str(manifest_file),
            }
        )

    retired_candidates = []
    archive_root = ROOT / "images" / "spark-debian" / "build" / "archived-manifests"
    if archive_root.exists():
        for cand_dir in sorted(p for p in archive_root.iterdir() if p.is_dir()):
            retired_candidates.append(
                {
                    "id": cand_dir.name,
                    "os": "debian-bookworm",
                    "status": "retired-rootfs-purged",
                    "superseded_by": active_baselines[0]["id"] if active_baselines else "golden-debian-trixie-0.1.0",
                    "archived_manifest_dir": str(cand_dir),
                    "retained_files": sorted(f.name for f in cand_dir.iterdir() if f.is_file()),
                }
            )

    releases = []
    dm_root = ROOT / "vaults" / "daemonless-machine"
    bench_file = dm_root / "reference-harness" / "artifacts" / "compiled" / "latency-benchmark.json"
    policy_file = dm_root / "reference-harness" / "policies" / "default-contract.json"
    if bench_file.exists() and policy_file.exists():
        bench = json.loads(bench_file.read_text(encoding="utf-8"))
        policy = json.loads(policy_file.read_text(encoding="utf-8"))
        releases.append(
            {
                "project": "the-daemonless-machine",
                "tag": "v1.0.1",
                "commit": "5704e5e",
                "repo_root": str(dm_root),
                "policy_contract": str(policy_file),
                "max_execution_ms": policy.get("max_execution_ms", 850),
                "benchmark_summary": str(bench_file),
                "metrics_ms": {
                    "min": bench["min_ms"],
                    "p50": bench["p50_ms"],
                    "p99": bench["p99_ms"],
                    "mean": bench["mean_ms"],
                },
                "compiled_artifacts": [
                    "artifacts/compiled/the-daemonless-machine.md",
                    "artifacts/compiled/the-daemonless-machine.html",
                    "artifacts/compiled/the-daemonless-machine.pdf",
                ],
            }
        )

    return {
        "schema_version": "1.0.0",
        "updated_at": datetime.now(timezone.utc).astimezone().isoformat(timespec="seconds"),
        "active_baselines": active_baselines,
        "retired_candidates": retired_candidates,
        "releases": releases,
    }


def main() -> None:
    ledger = build_ledger()
    LEDGER_PATH.write_text(json.dumps(ledger, indent=2) + "\n", encoding="utf-8")
    print(
        f"Rebuilt {LEDGER_PATH}: "
        f"{len(ledger['active_baselines'])} active, "
        f"{len(ledger['retired_candidates'])} retired, "
        f"{len(ledger['releases'])} releases"
    )


if __name__ == "__main__":
    main()
