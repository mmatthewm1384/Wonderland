#!/usr/bin/env python3
"""Sync /tmp/extracted-skills-validation.json into /Users/Wonderland/wonderland/registry/gemini-skills-v1.json."""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path


def compute_record_digest(skill: dict) -> str:
    payload = json.dumps(
        {
            "id": skill.get("id"),
            "slug": skill.get("slug"),
            "archive_sha256": skill.get("archive_sha256"),
            "repo_persistence": skill.get("repo_persistence"),
            "transfer_status": skill.get("transfer_status"),
            "provenance_class": skill.get("provenance_class"),
            "validation_status": skill.get("validation_status"),
            "evidence_state": skill.get("evidence_state"),
            "approval_status": skill.get("approval_status"),
        },
        sort_keys=True,
        separators=(",", ":"),
    )
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()


def sync_validation(
    registry_path: Path,
    validation_path: Path,
    dry_run: bool,
) -> dict:
    registry = json.loads(registry_path.read_text(encoding="utf-8"))
    validation = json.loads(validation_path.read_text(encoding="utf-8"))

    by_id: dict[str, dict] = {}
    for entry in validation.get("results", []):
        sid = f"{int(entry['id']):02d}"
        by_id[sid] = entry

    skills = registry.get("skills", [])
    synced_count = 0
    passed_count = 0
    failed_count = 0

    for skill in skills:
        sid = f"{int(skill['id']):02d}"
        skill["id"] = sid
        rep = by_id.get(sid)

        if rep is not None:
            synced_count += 1
            v_status = rep.get("status")
            is_pass = v_status == "PASS"

            skill["validation_status"] = "EXECUTED" if is_pass else "FAIL"
            skill["evidence_state"] = "VERIFIED_PASS" if is_pass else "VERIFIED_FAIL"
            skill["approval_status"] = "UNAPPROVED"
            skill["validation_record"] = {
                "source_report": str(validation_path),
                "status": v_status,
                "files": rep.get("files", []),
                "issues": rep.get("issues", []),
                "warnings": rep.get("warnings", []),
            }

            if is_pass:
                passed_count += 1
            else:
                failed_count += 1
        else:
            skill["approval_status"] = "UNAPPROVED"

        skill["checksum_sha256"] = compute_record_digest(skill)

    registry["validation_sync_meta"] = {
        "source_validation_report": str(validation_path),
        "skills_synced": synced_count,
        "validation_passed": passed_count,
        "validation_failed": failed_count,
        "dry_run": dry_run,
    }
    return registry


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Update validation_status and evidence_state in gemini-skills-v1.json while keeping approval_status UNAPPROVED."
    )
    parser.add_argument(
        "--registry",
        type=Path,
        default=Path("/Users/Wonderland/wonderland/registry/gemini-skills-v1.json"),
    )
    parser.add_argument(
        "--validation",
        type=Path,
        default=Path("/tmp/extracted-skills-validation.json"),
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Compute updated state without writing to --registry.",
    )
    args = parser.parse_args()

    updated = sync_validation(args.registry, args.validation, args.dry_run)
    if not args.dry_run:
        args.registry.write_text(json.dumps(updated, indent=2) + "\n", encoding="utf-8")

    meta = updated["validation_sync_meta"]
    print(
        f"Synced: {meta['skills_synced']} | PASS: {meta['validation_passed']} | "
        f"FAIL: {meta['validation_failed']} | dry_run={meta['dry_run']}"
    )


if __name__ == "__main__":
    main()
