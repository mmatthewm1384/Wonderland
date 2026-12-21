#!/usr/bin/env python3
"""Inspect SKILL.md frontmatter and headings across the 25 downloaded skill .zip archives."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import zipfile
from collections import defaultdict
from pathlib import Path
from typing import Any, cast

EXPECTED_ZIPS: list[str] = [
    "wonderland-architecture.zip",
    "wonderland-governance.zip",
    "wonderland-documentation.zip",
    "wonderland-evidence.zip",
    "wonderland-skill-authoring.zip",
    "wonderland-systems-engineering.zip",
    "wonderland-runtime-infrastructure.zip",
    "wonderland-memory-integrity.zip",
    "wonderland-verification-testing.zip",
    "wonderland-operations-recovery.zip",
    "wonderland-observability.zip",
    "wonderland-data-integrity.zip",
    "wonderland-change-management.zip",
    "wonderland-resource-governance.zip",
    "wonderland-interface-design.zip",
    "wonderland-identity-trust.zip",
    "wonderland-topology-federation.zip",
    "wonderland-policy-authorization.zip",
    "artifact-lifecycle-release-control.zip",
    "wonderland-dependency-compatibility-evolution.zip",
    "wonderland-security.zip",
    "wonderland-testing.zip",
    "wonderland-runtime-operations.zip",
    "wonderland-integration.zip",
    "wonderland-automation.zip",
]

FRONTMATTER_RE = re.compile(r"\A---\s*\r?\n(.*?)\r?\n---\s*(?:\r?\n|\Z)", re.DOTALL)
HEADING_RE = re.compile(r"^(#{1,6})\s+(.*?)\s*$")


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def parse_frontmatter_and_headings(markdown_text: str) -> tuple[dict[str, str], str | None, list[dict[str, object]]]:
    frontmatter_fields: dict[str, str] = {}
    frontmatter_raw: str | None = None
    body = markdown_text

    fm_match = FRONTMATTER_RE.match(markdown_text)
    if fm_match:
        frontmatter_raw = fm_match.group(1)
        body = markdown_text[fm_match.end():]
        for line in frontmatter_raw.splitlines():
            stripped = line.strip()
            if not stripped or stripped.startswith("#") or ":" not in line:
                continue
            key, val = line.split(":", 1)
            key = key.strip()
            val = val.strip().strip("'\"")
            if key:
                frontmatter_fields[key] = val

    headings: list[dict[str, object]] = []
    in_fence = False
    for line_no, line in enumerate(body.splitlines(), start=1):
        s = line.strip()
        if s.startswith("```") or s.startswith("~~~"):
            in_fence = not in_fence
            continue
        if in_fence:
            continue
        h_match = HEADING_RE.match(line)
        if h_match:
            headings.append({
                "line": line_no,
                "level": len(h_match.group(1)),
                "text": h_match.group(2).strip(),
            })

    return frontmatter_fields, frontmatter_raw, headings


def inspect_zips(zip_dir: Path) -> dict[str, object]:
    archives: list[dict[str, object]] = []
    missing_expected: list[str] = []
    name_to_sources: dict[str, list[str]] = defaultdict(list)

    found_files = sorted(zip_dir.glob("*.zip"))
    found_names = {p.name for p in found_files}
    for expected in EXPECTED_ZIPS:
        if expected not in found_names:
            missing_expected.append(expected)

    extra_files = sorted(p.name for p in found_files if p.name not in set(EXPECTED_ZIPS))

    for zip_path in found_files:
        record: dict[str, object] = {
            "archive": zip_path.name,
            "size_bytes": zip_path.stat().st_size,
            "sha256": sha256_file(zip_path),
            "skill_mds": [],
            "errors": [],
        }
        try:
            with zipfile.ZipFile(zip_path, "r") as zf:
                skill_entries = [
                    info for info in zf.infolist()
                    if not info.is_dir() and Path(info.filename).name == "SKILL.md"
                ]
                for info in sorted(skill_entries, key=lambda x: x.filename):
                    raw_bytes = zf.read(info.filename)
                    text = raw_bytes.decode("utf-8", errors="replace")
                    fm, fm_raw, headings = parse_frontmatter_and_headings(text)
                    entry_digest = hashlib.sha256(raw_bytes).hexdigest()
                    fm_name = fm.get("name")
                    if fm_name:
                        name_to_sources[fm_name].append(f"{zip_path.name}:{info.filename}")

                    cast(list[dict[str, Any]], record["skill_mds"]).append({
                        "member_path": info.filename,
                        "member_sha256": entry_digest,
                        "frontmatter": fm,
                        "frontmatter_raw": fm_raw,
                        "headings": headings,
                    })
        except (zipfile.BadZipFile, OSError) as exc:
            cast(list[str], record["errors"]).append(f"{type(exc).__name__}: {exc}")

        archives.append(record)

    duplicate_skill_names = {
        skill_name: sources
        for skill_name, sources in sorted(name_to_sources.items())
        if len(sources) > 1
    }

    return {
        "zip_dir": str(zip_dir),
        "archives_found_count": len(found_files),
        "missing_expected_count": len(missing_expected),
        "missing_expected": missing_expected,
        "extra_zips": extra_files,
        "duplicate_frontmatter_names": duplicate_skill_names,
        "archives": archives,
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Read-only inspection of SKILL.md frontmatter and headings across skill .zip archives."
    )
    parser.add_argument(
        "zip_dir",
        type=Path,
        help="Directory containing the 25 downloaded .zip files.",
    )
    parser.add_argument(
        "--out",
        type=Path,
        default=Path("/tmp/skill-zip-inspection.json"),
        help="Output JSON report path (default: /tmp/skill-zip-inspection.json).",
    )
    args = parser.parse_args()

    if not args.zip_dir.is_dir():
        raise SystemExit(f"Directory not found: {args.zip_dir}")

    report = inspect_zips(args.zip_dir)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")

    print(f"Archives inspected: {report['archives_found_count']}")
    print(f"Missing expected zips: {report['missing_expected_count']}")
    print(f"Duplicate frontmatter names: {len(cast(dict[str, Any], report["duplicate_frontmatter_names"]))}")
    print(f"Report written to: {args.out}")


if __name__ == "__main__":
    main()
