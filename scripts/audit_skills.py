#!/usr/bin/env python3
"""Audit Wonderland skill directories and optionally build deterministic ZIPs."""

from __future__ import annotations

import argparse
import hashlib
import io
import json
import re
import sys
import zipfile
from pathlib import Path
from typing import Any, cast

FIXED_ZIP_MTIME = (2026, 11, 26, 0, 0, 0)
NAME_RE = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")
SHARED_REF_FILES = {"references/shared-skill-contract.md"}
REF_LINK_RE = re.compile(
    r"(?:`|\]\()((?:references|scripts|assets)/[^`)\s]+)(?:`|\))"
)


def parse_frontmatter(text: str) -> tuple[dict[str, str], str, list[str]]:
    errors: list[str] = []
    if not text.startswith("---\n"):
        return {}, text, ["missing opening YAML front matter delimiter '---'"]
    parts = text.split("\n---\n", 1)
    if len(parts) != 2:
        return {}, text, ["missing closing YAML front matter delimiter '---'"]
    raw_fm, body = parts[0][4:], parts[1]
    fm: dict[str, str] = {}
    for line in raw_fm.splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        if ":" not in line:
            errors.append(f"malformed front matter line: {line!r}")
            continue
        key, val = line.split(":", 1)
        val = val.strip().strip('"').strip("'")
        fm[key.strip()] = val
    return fm, body, errors


def audit_skill_dir(skill_dir: Path, expected_count: int) -> dict[str, object]:
    name = skill_dir.name
    findings: list[dict[str, str]] = []

    def add(level: str, code: str, msg: str) -> None:
        findings.append({"level": level, "code": code, "msg": msg})

    if not NAME_RE.match(name):
        add("ERROR", "INVALID_DIR_NAME", f"directory name {name!r} is not lowercase hyphenated")

    skill_md = skill_dir / "SKILL.md"
    if not skill_md.is_file():
        add("ERROR", "MISSING_SKILL_MD", "SKILL.md is missing")
        return {"skill": name, "ok": False, "findings": findings}

    try:
        text = skill_md.read_text(encoding="utf-8")
    except UnicodeDecodeError as exc:
        add("ERROR", "ENCODING_ERROR", f"SKILL.md is not valid UTF-8: {exc}")
        return {"skill": name, "ok": False, "findings": findings}

    line_count = len(text.splitlines())
    fm, body, fm_errors = parse_frontmatter(text)
    for err in fm_errors:
        add("ERROR", "FRONTMATTER_INVALID", err)

    fm_name = fm.get("name", "")
    fm_desc = fm.get("description", "")
    if not fm_name:
        add("ERROR", "MISSING_FM_NAME", "front matter missing 'name'")
    elif fm_name != name:
        add("ERROR", "NAME_MISMATCH", f"front matter name {fm_name!r} != dir name {name!r}")

    if not fm_desc:
        add("ERROR", "MISSING_FM_DESC", "front matter missing 'description'")
    elif len(fm_desc) > 1024:
        add("WARN", "DESC_TOO_LONG", f"description length {len(fm_desc)} exceeds 1024 chars")

    if line_count > 500:
        add("WARN", "BODY_TOO_LONG", f"SKILL.md has {line_count} lines (>500)")

    # Check governance notice presence & status labels
    has_gov_section = "## Status and Governance Notice" in text
    has_gov_hierarchy = "Governance Hierarchy" in text
    if not has_gov_section:
        add("INFO", "NO_SCAFFOLD_GOV_NOTICE", "pre-scaffold skill without '## Status and Governance Notice' block")
    if not has_gov_hierarchy:
        add("INFO", "NO_SCAFFOLD_GOV_HIERARCHY", "pre-scaffold skill without 'Governance Hierarchy' reference")
    if "DRAFT_SCAFFOLD" in text and "UNAPPROVED" not in text:
        add("ERROR", "SCAFFOLD_APPROVAL_MISMATCH", "DRAFT_SCAFFOLD present without UNAPPROVED marker")

    # Check auxiliary files and backtick- or Markdown-referenced paths
    aux_files = sorted(
        p.relative_to(skill_dir).as_posix()
        for p in skill_dir.rglob("*")
        if p.is_file() and p.name != "SKILL.md"
    )
    referenced_paths = sorted(set(REF_LINK_RE.findall(body)))

    for rel in referenced_paths:
        target = skill_dir / rel
        if not target.is_file():
            add("ERROR", "BROKEN_REF_LINK", f"SKILL.md references missing file {rel!r}")

    referenced_set = set(referenced_paths)
    for aux in aux_files:
        if aux.startswith("references/") and aux not in referenced_set:
            if aux in SHARED_REF_FILES:
                add("INFO", "SHARED_REF", f"shared reference {aux!r} present in references/")
            else:
                add("WARN", "UNLINKED_REFERENCE", f"auxiliary file {aux!r} is not linked in SKILL.md")

    has_error = any(f["level"] == "ERROR" for f in findings)
    return {
        "skill": name,
        "ok": not has_error,
        "lines": line_count,
        "aux_count": len(aux_files),
        "referenced_count": len(referenced_paths),
        "findings": findings,
        "expected_total_note": f"target count {expected_count}",
    }


def build_deterministic_zip(skill_dir: Path, out_zip: Path) -> str:
    out_zip.parent.mkdir(parents=True, exist_ok=True)
    buf = io.BytesIO()
    files = sorted(
        (p for p in skill_dir.rglob("*") if p.is_file()),
        key=lambda p: p.relative_to(skill_dir.parent).as_posix(),
    )
    with zipfile.ZipFile(buf, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
        for file_path in files:
            arcname = file_path.relative_to(skill_dir.parent).as_posix()
            info = zipfile.ZipInfo(filename=arcname, date_time=FIXED_ZIP_MTIME)
            info.compress_type = zipfile.ZIP_DEFLATED
            # Standard regular file mode 0o644 in upper 16 bits of external_attr
            info.external_attr = (0o100644 << 16)
            data = file_path.read_bytes()
            zf.writestr(info, data)
    raw_bytes = buf.getvalue()
    out_zip.write_bytes(raw_bytes)
    return hashlib.sha256(raw_bytes).hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser(description="Audit Wonderland skills and build deterministic ZIPs.")
    parser.add_argument(
        "--skills-dir",
        type=Path,
        default=Path("/Users/wonderland/Wonderland/skills"),
        help="Path to the skills directory",
    )
    parser.add_argument(
        "--expected-count",
        type=int,
        default=50,
        help="Expected number of skill directories",
    )
    parser.add_argument(
        "--build-zips",
        action="store_true",
        help="Generate deterministic ZIP archives and SHA-256 manifest",
    )
    parser.add_argument(
        "--dist-dir",
        type=Path,
        default=Path("/Users/wonderland/Wonderland/.build/skills-dist"),
        help="Output directory for deterministic ZIPs and checksums",
    )
    parser.add_argument(
        "--json",
        action="store_true",
        help="Emit JSON report instead of plain text",
    )
    args = parser.parse_args()

    if not args.skills_dir.is_dir():
        print(f"ERROR: skills directory does not exist: {args.skills_dir}", file=sys.stderr)
        return 2

    skill_dirs = sorted(p for p in args.skills_dir.iterdir() if p.is_dir())
    results = [audit_skill_dir(d, args.expected_count) for d in skill_dirs]

    count_mismatch = len(skill_dirs) != args.expected_count
    typed_results = cast(list[dict[str, Any]], results)
    error_count = sum(1 for r in typed_results for f in r.get("findings", []) if isinstance(f, dict) and f.get("level") == "ERROR")
    warn_count = sum(1 for r in typed_results for f in r.get("findings", []) if isinstance(f, dict) and f.get("level") == "WARN")
    info_count = sum(1 for r in typed_results for f in r.get("findings", []) if isinstance(f, dict) and f.get("level") == "INFO")

    zip_records: list[dict[str, str]] = []
    if args.build_zips:
        for d in skill_dirs:
            zip_path = args.dist_dir / f"{d.name}.zip"
            digest = build_deterministic_zip(d, zip_path)
            zip_records.append({"skill": d.name, "zip": str(zip_path), "sha256": digest})
        manifest_path = args.dist_dir / "SHA256SUMS.txt"
        manifest_lines = [
            f"{rec['sha256']}  {Path(rec['zip']).name}" for rec in zip_records
        ]
        manifest_path.write_text("\n".join(manifest_lines) + "\n", encoding="utf-8")

    if args.json:
        payload = {
            "skills_dir": str(args.skills_dir),
            "found_count": len(skill_dirs),
            "expected_count": args.expected_count,
            "count_mismatch": count_mismatch,
            "error_count": error_count,
            "warn_count": warn_count,
            "info_count": info_count,
            "results": results,
            "zips": zip_records,
        }
        print(json.dumps(payload, indent=2))
    else:
        print(f"Skills directory: {args.skills_dir}")
        print(f"Directories found: {len(skill_dirs)} (expected: {args.expected_count})")
        print(f"Errors: {error_count} | Warnings: {warn_count} | Info: {info_count}")
        for r in cast(list[dict[str, Any]], results):
            raw_findings = r.get("findings", [])
            r_findings = [f for f in raw_findings if isinstance(f, dict)] if isinstance(raw_findings, list) else []
            if r_findings:
                print(
                    f"- {r.get('skill', '')} (lines={r.get('lines', -1)}, aux={r.get('aux_count', 0)}, refs={r.get('referenced_count', 0)}):"
                )
                for f in r_findings:
                    print(f"    [{f.get('level', '')}] {f.get('code', '')}: {f.get('msg', '')}")
        if zip_records:
            print(f"\nBuilt {len(zip_records)} deterministic ZIPs in {args.dist_dir}")
            print(f"Checksum manifest: {args.dist_dir / 'SHA256SUMS.txt'}")

    return 1 if (error_count > 0 or count_mismatch) else 0


if __name__ == "__main__":
    raise SystemExit(main())
