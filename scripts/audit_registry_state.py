#!/usr/bin/env python3
"""Audit checksums, approval_status, and the 27 MISSING skills in gemini-skills-v1.json."""

from __future__ import annotations

import argparse
import hashlib
import json
from collections import Counter, defaultdict
from pathlib import Path
from typing import Any, cast

FULL_DIGEST_FIELDS: tuple[str, ...] = (
    "id",
    "slug",
    "archive_sha256",
    "repo_persistence",
    "transfer_status",
    "provenance_class",
    "validation_status",
    "evidence_state",
    "approval_status",
)

LEGACY_6_DIGEST_FIELDS: tuple[str, ...] = (
    "id",
    "slug",
    "archive_sha256",
    "repo_persistence",
    "transfer_status",
    "provenance_class",
)


def compute_digest(skill: dict, fields: tuple[str, ...]) -> str:
    payload = json.dumps(
        {k: skill.get(k) for k in fields},
        sort_keys=True,
        separators=(",", ":"),
    )
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()


def audit_registry(registry_path: Path) -> dict[str, object]:
    registry = json.loads(registry_path.read_text(encoding="utf-8"))
    skills = registry.get("skills", [])

    full_match_count = 0
    legacy_match_count = 0
    checksum_mismatches: list[dict[str, str]] = []
    non_unapproved: list[dict[str, object]] = []
    missing_skills: list[dict[str, object]] = []
    missing_by_provenance: dict[str, list[str]] = defaultdict(list)

    for idx, skill in enumerate(skills):
        sid = f"{int(skill.get('id', idx + 1)):02d}"
        recorded = skill.get("checksum_sha256")
        full_expected = compute_digest(skill, FULL_DIGEST_FIELDS)
        legacy_expected = compute_digest(skill, LEGACY_6_DIGEST_FIELDS)

        if recorded == full_expected:
            full_match_count += 1
        elif recorded == legacy_expected:
            legacy_match_count += 1
        else:
            checksum_mismatches.append({
                "id": sid,
                "name": str(skill.get("name", "")),
                "recorded": str(recorded),
                "expected_full": full_expected,
            })

        approval = skill.get("approval_status")
        if approval != "UNAPPROVED":
            non_unapproved.append({
                "id": sid,
                "name": str(skill.get("name", "")),
                "approval_status": approval,
            })

        if skill.get("repo_persistence") == "MISSING":
            prov = str(skill.get("provenance_class", "UNSPECIFIED"))
            missing_by_provenance[prov].append(sid)
            missing_skills.append({
                "id": sid,
                "slug": str(skill.get("slug", "")),
                "name": str(skill.get("name", "")),
                "provenance_class": prov,
                "transfer_status": str(skill.get("transfer_status", "")),
                "evidence_state": str(skill.get("evidence_state", "")),
                "approval_status": str(approval),
            })

    return {
        "registry_path": str(registry_path),
        "total_skills": len(skills),
        "checksum_full_9field_matches": full_match_count,
        "checksum_legacy_6field_matches": legacy_match_count,
        "checksum_mismatches_count": len(checksum_mismatches),
        "checksum_mismatches": checksum_mismatches,
        "approval_counts": dict(Counter(s.get("approval_status") for s in skills)),
        "non_unapproved_count": len(non_unapproved),
        "non_unapproved": non_unapproved,
        "persistence_counts": dict(Counter(s.get("repo_persistence") for s in skills)),
        "missing_total": len(missing_skills),
        "missing_by_provenance_ids": dict(sorted(missing_by_provenance.items())),
        "missing_skills": missing_skills,
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Audit checksums, approval_status, and MISSING skills in gemini-skills-v1.json."
    )
    parser.add_argument(
        "--registry",
        type=Path,
        default=Path("/Users/wonderland/Wonderland/registry/gemini-skills-v1.json"),
    )
    parser.add_argument(
        "--out",
        type=Path,
        default=Path("/tmp/registry-audit-report.json"),
    )
    args = parser.parse_args()

    report = audit_registry(args.registry)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")

    print(f"Total skills: {report['total_skills']}")
    print(
        f"Checksums -> full(9-field): {report['checksum_full_9field_matches']} | "
        f"legacy(6-field): {report['checksum_legacy_6field_matches']} | "
        f"mismatches: {report['checksum_mismatches_count']}"
    )
    print(f"Approval counts: {report['approval_counts']} | non-UNAPPROVED: {report['non_unapproved_count']}")
    print(f"Persistence counts: {report['persistence_counts']} | MISSING: {report['missing_total']}")
    for prov, ids in cast(dict[str, list[str]], report["missing_by_provenance_ids"]).items():
        print(f"  {prov} ({len(ids)}): {ids}")
    for mm in cast(list[dict[str, Any]], report["checksum_mismatches"]):
        print(f"  [MISMATCH] {mm['id']} {mm['name']}")
    print(f"Report written to: {args.out}")


if __name__ == "__main__":
    main()
