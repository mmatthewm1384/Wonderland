#!/usr/bin/env python3
"""Populate explicit boundaries metadata across all 50 skills in gemini-skills-v1.json."""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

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

# Define critical non-overlapping peer pairs (symmetric tuples of normalized 2-digit IDs + rule).
CRITICAL_OVERLAP_PAIRS: tuple[tuple[str, str, str], ...] = (
    ("01", "06", "Architecture owns structural composition; Systems Engineering owns requirements decomposition and trade-off analysis."),
    ("02", "23", "Governance owns authority hierarchy and approval rules; Policy & Authorization owns runtime access/capability evaluation."),
    ("03", "13", "Documentation owns document standards and authored docs; Knowledge Architecture owns taxonomies, ontologies, and vocabularies."),
    ("04", "09", "Evidence owns provenance and claim substantiation; Verification & Testing owns test design and test execution."),
    ("04", "17", "Evidence owns claim substantiation and audit records; Content Identity & Provenance owns content hashes and immutable identity."),
    ("07", "10", "Runtime & Infrastructure owns execution substrates and runtime environments; Operations & Recovery owns runbooks and incident response."),
    ("07", "36", "Runtime & Infrastructure owns execution environments; Compute & Workload Scheduling owns placement and scheduling policies."),
    ("08", "37", "Memory & Data Integrity owns durable state consistency and recovery; Storage Architecture owns storage substrates and volumes."),
    ("14", "26", "Security Architecture owns security boundaries and defense-in-depth design; Threat Modeling owns attack-surface and adversarial scenarios."),
    ("14", "29", "Security Architecture owns security architecture; Secrets & Credential Operations owns secret storage, rotation, and revocation."),
    ("24", "18", "Artifact Lifecycle & Release Control owns release promotion and retirement; Change Management owns change proposals and impact review."),
)



def load_extra_pairs(pairs_file: Path | None) -> list[tuple[str, str, str]]:
    if pairs_file is None:
        return []
    raw = json.loads(pairs_file.read_text(encoding="utf-8"))
    extra: list[tuple[str, str, str]] = []
    for item in raw:
        if isinstance(item, dict):
            a = f"{int(item['id_a']):02d}"
            b = f"{int(item['id_b']):02d}"
            rule = str(item["rule"])
        else:
            a, b, rule = item
            a, b = f"{int(a):02d}", f"{int(b):02d}"
            rule = str(rule)
        extra.append((a, b, rule))
    return extra

def compute_full_digest(skill: dict) -> str:
    payload = json.dumps(
        {k: skill.get(k) for k in FULL_DIGEST_FIELDS},
        sort_keys=True,
        separators=(",", ":"),
    )
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()


def populate_boundaries(registry_path: Path, dry_run: bool, pairs_file: Path | None = None) -> dict[str, object]:
    registry = json.loads(registry_path.read_text(encoding="utf-8"))
    skills = registry.get("skills", [])

    peers_by_id: dict[str, list[dict[str, str]]] = {}
    all_pairs = list(CRITICAL_OVERLAP_PAIRS) + load_extra_pairs(pairs_file)
    for a, b, rule in all_pairs:
        peers_by_id.setdefault(f"{int(a):02d}", []).append({"peer_id": f"{int(b):02d}", "boundary_rule": rule})
        peers_by_id.setdefault(f"{int(b):02d}", []).append({"peer_id": f"{int(a):02d}", "boundary_rule": rule})

    updated_count = 0
    edge_count = 0

    for skill in skills:
        sid = f"{int(skill['id']):02d}"
        skill["id"] = sid
        peer_list = sorted(peers_by_id.get(sid, []), key=lambda x: x["peer_id"])
        edge_count += len(peer_list)

        skill["boundaries"] = {
            "domain": skill.get("domain", ""),
            "primary_responsibility": skill.get("primary_responsibility", ""),
            "non_overlapping_peers": peer_list,
            "exclusions": [
                "Does not grant self-approval or treat validation/persistence as governance approval.",
                "Does not claim authority outside primary_responsibility or assigned domain.",
            ],
        }
        skill["approval_status"] = "UNAPPROVED"
        skill["checksum_sha256"] = compute_full_digest(skill)
        updated_count += 1

    registry["boundaries_meta"] = {
        "skills_with_boundaries": updated_count,
        "critical_overlap_pairs_count": len(all_pairs),
        "total_directed_peer_edges": edge_count,
        "dry_run": dry_run,
    }

    if not dry_run:
        registry_path.write_text(json.dumps(registry, indent=2) + "\n", encoding="utf-8")

    return registry["boundaries_meta"]


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Populate boundaries metadata in gemini-skills-v1.json."
    )
    parser.add_argument(
        "--registry",
        type=Path,
        default=Path("/Users/Wonderland/wonderland/registry/gemini-skills-v1.json"),
    )
    parser.add_argument(
        "--pairs-file",
        type=Path,
        default=None,
        help="Optional JSON file containing extra [id_a, id_b, rule] or {id_a, id_b, rule} pairs.",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Compute boundary summary without modifying --registry.",
    )
    args = parser.parse_args()

    meta = populate_boundaries(args.registry, args.dry_run, args.pairs_file)
    print(json.dumps(meta, indent=2))


if __name__ == "__main__":
    main()
