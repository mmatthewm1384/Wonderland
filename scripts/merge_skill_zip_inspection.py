#!/usr/bin/env python3
"""Merge /tmp/skill-zip-inspection.json into /Users/wonderland/Wonderland/registry/gemini-skills-v1.json."""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

DEFAULT_ZIP_TO_ID: dict[str, str] = {
    "wonderland-architecture.zip": "01",
    "wonderland-governance.zip": "02",
    "wonderland-documentation.zip": "03",
    "wonderland-evidence.zip": "04",
    "wonderland-skill-authoring.zip": "05",
    "wonderland-systems-engineering.zip": "06",
    "wonderland-runtime-infrastructure.zip": "07",
    "wonderland-memory-integrity.zip": "08",
    "wonderland-verification-testing.zip": "09",
    "wonderland-operations-recovery.zip": "10",
    "wonderland-observability.zip": "16",
    "wonderland-change-management.zip": "18",
    "wonderland-resource-governance.zip": "19",
    "wonderland-interface-design.zip": "20",
    "wonderland-identity-trust.zip": "21",
    "wonderland-topology-federation.zip": "22",
    "wonderland-policy-authorization.zip": "23",
    "artifact-lifecycle-release-control.zip": "24",
    "wonderland-dependency-compatibility-evolution.zip": "25",
}

AMBIGUOUS_ZIPS: set[str] = {
    "wonderland-data-integrity.zip",
    "wonderland-testing.zip",
    "wonderland-security.zip",
    "wonderland-runtime-operations.zip",
    "wonderland-integration.zip",
    "wonderland-automation.zip",
}


def compute_record_digest(skill: dict) -> str:
    payload = json.dumps(
        {
            "id": skill.get("id"),
            "slug": skill.get("slug"),
            "archive_sha256": skill.get("archive_sha256"),
            "repo_persistence": skill.get("repo_persistence"),
            "transfer_status": skill.get("transfer_status"),
            "provenance_class": skill.get("provenance_class"),
        },
        sort_keys=True,
        separators=(",", ":"),
    )
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()


def merge_inspection(
    registry_path: Path,
    inspection_path: Path,
    resolutions_path: Path | None,
) -> dict:
    registry = json.loads(registry_path.read_text(encoding="utf-8"))
    inspection = json.loads(inspection_path.read_text(encoding="utf-8"))

    resolutions: dict[str, dict] = {}
    if resolutions_path is not None:
        raw_res = json.loads(resolutions_path.read_text(encoding="utf-8"))
        if not isinstance(raw_res, dict):
            raise ValueError("Resolutions file must be a JSON object mapping archive filename -> resolution.")
        resolutions = raw_res

    archives_by_name: dict[str, dict] = {
        a["archive"]: a for a in inspection.get("archives", []) if "archive" in a
    }

    # Verify all non-ambiguous zips and all resolved ambiguous zips have explicit target IDs
    assigned_by_id: dict[str, list[dict]] = {}
    unassigned_archives: list[str] = []

    for arch_name, arch in sorted(archives_by_name.items()):
        res = resolutions.get(arch_name, {})
        disposition = res.get("disposition", "BIND")

        if disposition == "REJECT_OVERLAP" or disposition == "DEFER":
            unassigned_archives.append(f"{arch_name} ({disposition})")
            continue

        target_id = res.get("target_id") or DEFAULT_ZIP_TO_ID.get(arch_name)
        if not target_id:
            if arch_name in AMBIGUOUS_ZIPS:
                raise ValueError(
                    f"Ambiguous archive '{arch_name}' has no target_id in --resolutions. "
                    f"Specify target_id or disposition ('REJECT_OVERLAP' / 'DEFER') first."
                )
            unassigned_archives.append(f"{arch_name} (unmapped)")
            continue

        tid = f"{int(target_id):02d}"
        assigned_by_id.setdefault(tid, []).append({
            "archive": arch_name,
            "archive_sha256": arch.get("sha256", ""),
            "skill_mds": arch.get("skill_mds", []),
            "resolution": res,
        })

    # Fail closed if two archives are bound to the same catalog ID without explicit winner/merge
    for tid, bound_list in assigned_by_id.items():
        if len(bound_list) > 1:
            names = [b["archive"] for b in bound_list]
            raise ValueError(f"Multiple archives bound to skill ID {tid}: {names}. Resolve collision first.")

    skills = registry.get("skills", [])
    for skill in skills:
        sid = f"{int(skill['id']):02d}"
        skill["id"] = sid
        if sid in assigned_by_id:
            bound = assigned_by_id[sid][0]
            res = bound["resolution"]
            primary_md = (bound["skill_mds"] or [{}])[0]
            fm = primary_md.get("frontmatter", {})

            skill["archive_source"] = {
                "archive_name": bound["archive"],
                "archive_sha256": bound["archive_sha256"],
                "skill_md_member": primary_md.get("member_path"),
                "skill_md_sha256": primary_md.get("member_sha256"),
                "frontmatter_name": fm.get("name"),
                "frontmatter_description": fm.get("description"),
                "headings_count": len(primary_md.get("headings", [])),
            }
            skill["archive_sha256"] = bound["archive_sha256"]
            skill["transfer_status"] = "TRANSFERRED"
            # Keep repo_persistence as MISSING until extracted/written under /Users/wonderland/Wonderland
            skill.setdefault("repo_persistence", "MISSING")
            if "provenance_class" in res:
                skill["provenance_class"] = res["provenance_class"]
            elif skill.get("provenance_class") not in {
                "KNOWN_IDENTITY",
                "UNKNOWN_SOURCE_RECOVERY_REQUIRED",
                "PROPOSED_NOT_YET_AUTHORED",
            }:
                skill["provenance_class"] = "KNOWN_IDENTITY"

            if "validation_status" in res:
                skill["validation_status"] = res["validation_status"]
            else:
                skill["validation_status"] = "EXECUTED" if primary_md else "BLOCKED"

            # Never auto-approve unless explicitly set in resolution
            if "approval_status" in res:
                skill["approval_status"] = res["approval_status"]
            else:
                skill.setdefault("approval_status", "UNAPPROVED")

        skill["checksum_sha256"] = compute_record_digest(skill)

    registry["inspection_merge_meta"] = {
        "source_inspection": str(inspection_path),
        "resolutions_file": str(resolutions_path) if resolutions_path else None,
        "bound_skills_count": len(assigned_by_id),
        "unassigned_archives": unassigned_archives,
    }
    return registry


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Merge resolved /tmp/skill-zip-inspection.json into gemini-skills-v1.json."
    )
    parser.add_argument(
        "--registry",
        type=Path,
        default=Path("/Users/wonderland/Wonderland/registry/gemini-skills-v1.json"),
    )
    parser.add_argument(
        "--inspection",
        type=Path,
        default=Path("/tmp/skill-zip-inspection.json"),
    )
    parser.add_argument(
        "--resolutions",
        type=Path,
        default=None,
        help="Optional JSON file resolving ambiguous archives (target_id or disposition).",
    )
    parser.add_argument(
        "--out",
        type=Path,
        default=None,
        help="Output path (defaults to overwriting --registry).",
    )
    args = parser.parse_args()

    merged = merge_inspection(args.registry, args.inspection, args.resolutions)
    out_path = args.out or args.registry
    out_path.write_text(json.dumps(merged, indent=2) + "\n", encoding="utf-8")
    print(f"Merged {merged['inspection_merge_meta']['bound_skills_count']} archives into {out_path}")


if __name__ == "__main__":
    main()
