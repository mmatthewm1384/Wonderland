#!/usr/bin/env python3
"""Scaffold draft SKILL.md packages for unpersisted skill IDs without granting approval."""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
from typing import Any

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


def normalize_id(raw: object) -> str:
    s = str(raw).strip()
    return f"{int(s):02d}" if s.isdigit() else s


def compute_full_digest(skill: dict) -> str:
    payload = json.dumps(
        {k: skill.get(k) for k in FULL_DIGEST_FIELDS},
        sort_keys=True,
        separators=(",", ":"),
    )
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()


def render_skill_md(skill: dict, id_to_name: dict[str, str]) -> str:
    sid = normalize_id(skill["id"])
    slug = str(skill["slug"])
    pkg_name = f"wonderland-{slug}"
    title = str(skill["name"])
    domain = str(skill.get("domain", "UNSPECIFIED"))
    resp = str(skill.get("primary_responsibility", ""))
    prov = str(skill.get("provenance_class", "PROPOSED_NOT_YET_AUTHORED"))
    transfer = str(skill.get("transfer_status", "NOT_APPLICABLE"))

    raw_boundaries = skill.get("boundaries")
    boundaries: dict[str, Any] = raw_boundaries if isinstance(raw_boundaries, dict) else {}
    raw_peers = boundaries.get("non_overlapping_peers")
    peers: list[dict[str, Any]] = [x for x in raw_peers if isinstance(x, dict)] if isinstance(raw_peers, list) else []

    if peers:
        peer_lines = "\n".join(
            f"- **Peer {normalize_id(p.get('peer_id'))} ({id_to_name.get(normalize_id(p.get('peer_id')), 'Peer')}):** "
            f"{p.get('boundary_rule', '')}"
            for p in peers
        )
    else:
        peer_lines = "- No explicit peer overlap rule recorded in the registry yet; stay strictly within primary responsibility."

    description = (
        f"{title} ({domain}). Draft scaffold for skill ID {sid} ({prov}); "
        "apply Wonderland governance boundaries without claiming approval, validation, or certification."
    )

    return f"""---
name: {pkg_name}
description: "{description.replace('"', '\\"')}"
---

# {title}

## Status and Governance Notice
- **Skill ID:** `{sid}` | **Slug:** `{slug}` | **Domain:** `{domain}`
- **Provenance Class:** `{prov}` | **Transfer Status:** `{transfer}` | **Approval Status:** `UNAPPROVED`
- This package is a **draft scaffold** (`repo_persistence: DRAFT_SCAFFOLD` until verified/persisted). Scaffolding does not constitute governance approval, validation, adoption, or certification.

## Governance Hierarchy
Wonderland Constitution → Wonderland Operating Standard → Domain Standards → Policies → ADRs → Technical Specifications → Operational Runbooks → Evidence Records → Implementation Guides.

If a conflict exists between a draft note and a higher-authority governance artifact, stop and report the conflict.

## Primary Responsibility
{resp}

## Non-Overlapping Peer Boundaries
{peer_lines}

## Out of Scope
- Granting or implying governance approval (`UNAPPROVED` remains in force until an authorized decision occurs).
- Claiming test execution, validation, or certification without recorded evidence.
- Expanding scope into peer responsibilities listed above.
"""


def scaffold_skills(
    registry_path: Path,
    target_root: Path,
    ids_filter: set[str] | None,
    overwrite: bool,
    dry_run: bool,
    update_registry: bool,
) -> dict[str, object]:
    registry = json.loads(registry_path.read_text(encoding="utf-8"))
    skills = registry.get("skills", [])
    id_to_name = {normalize_id(s["id"]): str(s["name"]) for s in skills}

    created: list[str] = []
    skipped_existing: list[str] = []
    registry_updated_ids: list[str] = []

    for skill in skills:
        sid = normalize_id(skill["id"])
        if ids_filter is not None and sid not in ids_filter:
            continue
        if ids_filter is None and skill.get("repo_persistence") != "MISSING":
            continue

        pkg_dir = target_root / f"wonderland-{skill['slug']}"
        skill_md_path = pkg_dir / "SKILL.md"

        if skill_md_path.exists() and not overwrite:
            skipped_existing.append(sid)
            continue

        content = render_skill_md(skill, id_to_name)
        if not dry_run:
            pkg_dir.mkdir(parents=True, exist_ok=True)
            skill_md_path.write_text(content, encoding="utf-8")

        created.append(sid)

        if update_registry:
            skill["repo_persistence"] = "DRAFT_SCAFFOLD"
            skill["approval_status"] = "UNAPPROVED"
            skill["checksum_sha256"] = compute_full_digest(skill)
            registry_updated_ids.append(sid)

    if update_registry and not dry_run and registry_updated_ids:
        registry_path.write_text(json.dumps(registry, indent=2) + "\n", encoding="utf-8")

    return {
        "dry_run": dry_run,
        "update_registry": update_registry,
        "scaffolded_count": len(created),
        "scaffolded_ids": created,
        "skipped_existing_count": len(skipped_existing),
        "skipped_existing_ids": skipped_existing,
        "registry_updated_count": len(registry_updated_ids),
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Scaffold draft SKILL.md packages for missing Wonderland skills."
    )
    parser.add_argument(
        "--registry",
        type=Path,
        default=Path("/Users/wonderland/Wonderland/registry/gemini-skills-v1.json"),
    )
    parser.add_argument(
        "--target-root",
        type=Path,
        default=Path("/Users/wonderland/Wonderland"),
    )
    parser.add_argument(
        "--ids",
        nargs="+",
        default=None,
        help="Optional list of skill IDs (e.g., 11 12 13 15). Defaults to all repo_persistence == MISSING skills.",
    )
    parser.add_argument(
        "--overwrite",
        action="store_true",
        help="Overwrite existing SKILL.md files if present.",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Preview IDs to scaffold without writing files.",
    )
    parser.add_argument(
        "--update-registry",
        action="store_true",
        help="Also set repo_persistence='DRAFT_SCAFFOLD' and refresh 9-field checksums in --registry.",
    )
    args = parser.parse_args()

    ids_filter = {normalize_id(x) for x in args.ids} if args.ids else None
    result = scaffold_skills(
        registry_path=args.registry,
        target_root=args.target_root,
        ids_filter=ids_filter,
        overwrite=args.overwrite,
        dry_run=args.dry_run,
        update_registry=args.update_registry,
    )
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
