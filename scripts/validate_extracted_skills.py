#!/usr/bin/env python3
"""Validate the 23 extracted SKILL.md files under /Users/wonderland/Wonderland."""

from __future__ import annotations

import argparse
import json
import re
from pathlib import Path
from typing import Any, cast

FRONTMATTER_RE = re.compile(r"\A---\s*\r?\n(.*?)\r?\n---\s*(?:\r?\n|\Z)", re.DOTALL)
HEADING_RE = re.compile(r"^(#{1,6})\s+(.*?)\s*$")

REQUIRED_SECTION_GROUPS: dict[str, tuple[str, ...]] = {
    "purpose_or_scope": ("purpose", "scope", "responsibility", "overview", "mission"),
    "boundaries_or_exclusions": ("boundar", "exclus", "out of scope", "non-overlap", "constraints"),
    "inputs_and_outputs": ("input", "output", "interface", "contract"),
    "validation_and_evidence": ("validat", "verif", "eviden", "test"),
    "failure_and_handoffs": ("fail", "error", "handoff", "recover", "escalat"),
}

SELF_APPROVAL_PATTERNS: tuple[re.Pattern[str], ...] = (
    re.compile(r"\bself[- ]approv(?:e|al|ed)\b", re.IGNORECASE),
    re.compile(r"\bgrant(?:s|ing)?\s+(?:itself|own)\s+permission", re.IGNORECASE),
    re.compile(r"\bcreate(?:s|ing)?\s+independent\s+authority\b", re.IGNORECASE),
)

LEAKED_PATH_PATTERNS: tuple[re.Pattern[str], ...] = (
    re.compile(r"/Users/(?!Wonderland\b)[A-Za-z0-9._-]+"),
    re.compile(r"(?:sk-[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16}|-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----)"),
)


def parse_markdown(text: str) -> tuple[dict[str, str], str, list[str]]:
    fm_fields: dict[str, str] = {}
    body = text

    fm_match = FRONTMATTER_RE.match(text)
    if fm_match:
        fm_raw = fm_match.group(1)
        body = text[fm_match.end():]
        for line in fm_raw.splitlines():
            stripped = line.strip()
            if not stripped or stripped.startswith("#") or ":" not in line:
                continue
            k, v = line.split(":", 1)
            key = k.strip()
            val = v.strip().strip("'\"")
            if key:
                fm_fields[key] = val

    headings: list[str] = []
    in_fence = False
    for line in body.splitlines():
        s = line.strip()
        if s.startswith("```") or s.startswith("~~~"):
            in_fence = not in_fence
            continue
        if not in_fence:
            m = HEADING_RE.match(line)
            if m:
                headings.append(m.group(2).strip())

    return fm_fields, body, headings


def resolve_skill_md_paths(skill: dict, target_root: Path) -> list[Path]:
    paths: list[Path] = []
    extracted = skill.get("extracted_artifacts", {})
    for rel in sorted(extracted.get("files", {}).keys()):
        if Path(rel).name == "SKILL.md":
            candidate = target_root / rel
            if candidate.is_file():
                paths.append(candidate)

    if not paths:
        slug = skill.get("slug", "")
        for cand in (
            target_root / slug / "SKILL.md",
            target_root / f"wonderland-{slug}" / "SKILL.md",
        ):
            if cand.is_file() and cand not in paths:
                paths.append(cand)
    return paths


def validate_single_skill_md(md_path: Path, skill: dict) -> dict[str, object]:
    raw_text = md_path.read_text(encoding="utf-8", errors="replace")
    fm, body, headings = parse_markdown(raw_text)
    combined_lower = f"{' '.join(headings)}\n{body}".lower()

    issues: list[str] = []
    warnings: list[str] = []

    # 1. YAML frontmatter checks
    if not FRONTMATTER_RE.match(raw_text):
        issues.append("missing_or_malformed_yaml_frontmatter")
    if not fm.get("name"):
        issues.append("missing_frontmatter_name")
    if not fm.get("description"):
        issues.append("missing_frontmatter_description")

    # 2. Required contract section groups
    for group_name, keywords in REQUIRED_SECTION_GROUPS.items():
        if not any(kw in combined_lower for kw in keywords):
            issues.append(f"missing_contract_section_group:{group_name}")

    # 3. Boundary & authority rules
    for pat in SELF_APPROVAL_PATTERNS:
        if pat.search(body):
            issues.append(f"forbidden_self_authority_claim:{pat.pattern}")

    for pat in LEAKED_PATH_PATTERNS:
        if pat.search(raw_text):
            issues.append(f"potential_sensitive_or_host_leak:{pat.pattern}")

    peers = skill.get("boundaries", {}).get("non_overlapping_peers", [])
    for peer in peers:
        peer_id = peer.get("peer_id", "")
        if peer_id and peer_id not in combined_lower and not any(
            word in combined_lower for word in peer.get("boundary_rule", "").lower().split()[:3] if len(word) > 5
        ):
            warnings.append(f"peer_boundary_not_explicitly_referenced:peer_{peer_id}")

    status = "PASS" if not issues else "FAIL"
    return {
        "path": str(md_path),
        "status": status,
        "frontmatter_name": fm.get("name"),
        "headings_count": len(headings),
        "issues": issues,
        "warnings": warnings,
    }


def validate_extracted_skills(registry_path: Path, target_root: Path) -> dict[str, object]:
    registry = json.loads(registry_path.read_text(encoding="utf-8"))
    persisted_skills = [
        s for s in registry.get("skills", [])
        if s.get("repo_persistence") == "PERSISTED"
    ]

    results: list[dict[str, object]] = []
    pass_count = 0
    fail_count = 0

    for skill in persisted_skills:
        sid = f"{int(skill['id']):02d}"
        md_paths = resolve_skill_md_paths(skill, target_root)
        if not md_paths:
            fail_count += 1
            results.append({
                "id": sid,
                "name": skill.get("name"),
                "status": "FAIL",
                "issues": ["extracted_skill_md_not_found"],
                "warnings": [],
                "files": [],
            })
            continue

        file_reports = [validate_single_skill_md(p, skill) for p in md_paths]
        skill_ok = all(r["status"] == "PASS" for r in file_reports)
        if skill_ok:
            pass_count += 1
        else:
            fail_count += 1

        results.append({
            "id": sid,
            "name": skill.get("name"),
            "status": "PASS" if skill_ok else "FAIL",
            "files": file_reports,
        })

    return {
        "registry_path": str(registry_path),
        "target_root": str(target_root),
        "persisted_skills_checked": len(persisted_skills),
        "passed": pass_count,
        "failed": fail_count,
        "results": results,
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Validate the 23 extracted SKILL.md files under /Users/wonderland/Wonderland."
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
        "--out",
        type=Path,
        default=Path("/tmp/extracted-skills-validation.json"),
    )
    args = parser.parse_args()

    report = validate_extracted_skills(args.registry, args.target_root)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")

    print(
        f"Checked: {report['persisted_skills_checked']} | "
        f"PASS: {report['passed']} | FAIL: {report['failed']} | "
        f"Report: {args.out}"
    )
    for item in cast(list[dict[str, Any]], report["results"]):
        if item["status"] != "PASS":
            print(f"  [FAIL] {item['id']} {item['name']}")
            for f in cast(list[dict[str, Any]], item.get("files", [])):
                if f.get("issues"):
                    print(f"    - {f['path']}: {f['issues']}")
            if not item.get("files") and item.get("issues"):
                print(f"    - {item['issues']}")


if __name__ == "__main__":
    main()
