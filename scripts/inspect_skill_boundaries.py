#!/usr/bin/env python3
"""Inspect boundary definitions across all 50 skills in gemini-skills-v1.json."""

from __future__ import annotations

import argparse
import json
from collections import Counter, defaultdict
from pathlib import Path
from typing import Any, cast


def normalize_id(raw_id: object, fallback_idx: int) -> str:
    if raw_id is None:
        return f"{fallback_idx:02d}"
    s = str(raw_id).strip()
    return f"{int(s):02d}" if s.isdigit() else s


def extract_boundary_entries(skill: dict) -> tuple[list[dict], list[str]]:
    """Return (peer_edges, notes) across common boundary field shapes."""
    peers: list[dict] = []
    notes: list[str] = []

    b = skill.get("boundaries")
    if isinstance(b, dict):
        for p in b.get("non_overlapping_peers") or []:
            if isinstance(p, dict):
                peers.append(p)
            elif p is not None:
                peers.append({"peer_id": str(p)})
        for key in ("exclusions", "out_of_scope", "rules", "notes", "summary"):
            val = b.get(key)
            if isinstance(val, list):
                notes.extend(str(x) for x in val if x)
            elif isinstance(val, str) and val.strip():
                notes.append(val.strip())
    elif isinstance(b, list):
        for item in b:
            if isinstance(item, dict):
                peers.append(item)
            elif item is not None:
                notes.append(str(item))
    elif isinstance(b, str) and b.strip():
        notes.append(b.strip())

    for alt_key in ("non_overlapping_peers", "overlap_pairs", "boundary_rules", "exclusions"):
        alt = skill.get(alt_key)
        if isinstance(alt, list):
            for item in alt:
                if isinstance(item, dict):
                    peers.append(item)
                elif item is not None:
                    notes.append(str(item))
        elif isinstance(alt, str) and alt.strip():
            notes.append(alt.strip())

    return peers, notes


def inspect_boundaries(registry_path: Path) -> dict[str, object]:
    registry = json.loads(registry_path.read_text(encoding="utf-8"))
    skills = registry.get("skills", [])

    by_id: dict[str, dict] = {}
    ordered_ids: list[str] = []
    for idx, skill in enumerate(skills):
        sid = normalize_id(skill.get("id"), idx + 1)
        by_id[sid] = skill
        ordered_ids.append(sid)

    edges_from: dict[str, set[str]] = defaultdict(set)
    skill_reports: list[dict[str, object]] = []
    missing_boundaries: list[str] = []
    unknown_peer_refs: list[dict[str, str]] = []
    domain_counts: Counter[str] = Counter()

    for sid in ordered_ids:
        skill = by_id[sid]
        domain = str(skill.get("domain", "UNSPECIFIED"))
        domain_counts[domain] += 1
        peers, notes = extract_boundary_entries(skill)

        normalized_peers: list[dict[str, str]] = []
        for p in peers:
            raw_peer = p.get("peer_id") or p.get("id") or p.get("target_id") or ""
            pid = normalize_id(raw_peer, 0) if str(raw_peer).strip().isdigit() else str(raw_peer).strip()
            rule = str(p.get("boundary_rule") or p.get("rule") or p.get("reason") or "")
            if pid:
                normalized_peers.append({"peer_id": pid, "boundary_rule": rule})
                edges_from[sid].add(pid)
                if pid not in by_id:
                    unknown_peer_refs.append({"skill_id": sid, "peer_id": pid})

        has_boundary = bool(normalized_peers or notes)
        if not has_boundary:
            missing_boundaries.append(sid)

        skill_reports.append({
            "id": sid,
            "name": str(skill.get("name", "")),
            "slug": str(skill.get("slug", "")),
            "domain": domain,
            "provenance_class": str(skill.get("provenance_class", "")),
            "repo_persistence": str(skill.get("repo_persistence", "")),
            "has_boundary_definition": has_boundary,
            "peer_count": len(normalized_peers),
            "peers": normalized_peers,
            "notes": notes,
        })

    # Detect directed pairs (A -> B) where (B -> A) is absent
    asymmetric_pairs: list[dict[str, str]] = []
    for src, targets in sorted(edges_from.items()):
        for dst in sorted(targets):
            if dst in by_id and src not in edges_from.get(dst, set()):
                asymmetric_pairs.append({
                    "from_id": src,
                    "from_name": str(by_id[src].get("name", "")),
                    "to_id": dst,
                    "to_name": str(by_id[dst].get("name", "")),
                })

    total_directed_edges = sum(len(v) for v in edges_from.values())

    return {
        "registry_path": str(registry_path),
        "total_skills": len(ordered_ids),
        "domain_counts": dict(domain_counts),
        "skills_with_boundary_definitions": len(ordered_ids) - len(missing_boundaries),
        "skills_without_boundary_definitions_count": len(missing_boundaries),
        "skills_without_boundary_definitions": missing_boundaries,
        "total_directed_peer_edges": total_directed_edges,
        "asymmetric_peer_edges_count": len(asymmetric_pairs),
        "asymmetric_peer_edges": asymmetric_pairs,
        "unknown_peer_refs_count": len(unknown_peer_refs),
        "unknown_peer_refs": unknown_peer_refs,
        "skills": skill_reports,
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Inspect boundary definitions across all 50 skills in gemini-skills-v1.json."
    )
    parser.add_argument(
        "--registry",
        type=Path,
        default=Path("/Users/wonderland/Wonderland/registry/gemini-skills-v1.json"),
    )
    parser.add_argument(
        "--out",
        type=Path,
        default=Path("/tmp/skill-boundaries-report.json"),
    )
    args = parser.parse_args()

    report = inspect_boundaries(args.registry)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")

    print(f"Total skills: {report['total_skills']}")
    print(
        f"With boundary defs: {report['skills_with_boundary_definitions']} | "
        f"Without boundary defs: {report['skills_without_boundary_definitions_count']}"
    )
    if report["skills_without_boundary_definitions"]:
        print("  Missing boundary IDs:", report["skills_without_boundary_definitions"])
    print(
        f"Directed peer edges: {report['total_directed_peer_edges']} | "
        f"Asymmetric edges: {report['asymmetric_peer_edges_count']} | "
        f"Unknown peer refs: {report['unknown_peer_refs_count']}"
    )
    for asym in cast(list[dict[str, Any]], report["asymmetric_peer_edges"]):
        print(
            f"  [ASYMMETRIC] {asym['from_id']} ({asym['from_name']}) -> "
            f"{asym['to_id']} ({asym['to_name']}) lacks reverse link"
        )
    print(f"Report written to: {args.out}")


if __name__ == "__main__":
    main()
