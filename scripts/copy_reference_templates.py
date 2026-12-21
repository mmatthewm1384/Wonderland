#!/usr/bin/env python3
"""Copy reference template files from deferred/rejected zips into /Users/wonderland/Wonderland/templates."""

from __future__ import annotations

import argparse
import hashlib
import shutil
import zipfile
from pathlib import Path
from typing import Any, cast

ARCHIVE_TEMPLATES: dict[str, tuple[str, ...]] = {
    "wonderland-runtime-operations.zip": (
        "wonderland-runtime-operations/references/lifecycle-runbook-template.md",
        "wonderland-runtime-operations/references/state-and-recovery.md",
    ),
    "wonderland-testing.zip": (
        "wonderland-testing/references/test-plan-template.md",
        "wonderland-testing/references/outcomes-and-evidence.md",
    ),
}


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def copy_templates(zip_dir: Path, templates_dir: Path, flat: bool) -> dict[str, object]:
    templates_resolved = templates_dir.resolve()
    copied: list[dict[str, str]] = []
    errors: list[str] = []

    for archive_name, member_paths in ARCHIVE_TEMPLATES.items():
        zip_path = zip_dir / archive_name
        if not zip_path.is_file():
            errors.append(f"Missing archive: {zip_path}")
            continue

        archive_prefix = archive_name.removesuffix(".zip")
        try:
            with zipfile.ZipFile(zip_path, "r") as zf:
                available = {info.filename: info for info in zf.infolist() if not info.is_dir()}
                for member in member_paths:
                    if member not in available:
                        errors.append(f"Missing member '{member}' in {archive_name}")
                        continue

                    raw_bytes = zf.read(member)
                    expected_digest = sha256_bytes(raw_bytes)
                    leaf_name = Path(member).name
                    dest_path = (
                        templates_dir / leaf_name
                        if flat
                        else templates_dir / archive_prefix / leaf_name
                    ).resolve()

                    if dest_path != templates_resolved and templates_resolved not in dest_path.parents:
                        errors.append(f"Blocked unsafe destination path: {dest_path}")
                        continue

                    dest_path.parent.mkdir(parents=True, exist_ok=True)
                    with zf.open(available[member], "r") as src, dest_path.open("wb") as dst:
                        shutil.copyfileobj(src, dst)

                    if not dest_path.is_file():
                        errors.append(f"Read-back failed (file missing): {dest_path}")
                        continue

                    observed_digest = sha256_file(dest_path)
                    if observed_digest != expected_digest:
                        errors.append(
                            f"Digest mismatch on {dest_path}: expected {expected_digest}, got {observed_digest}"
                        )
                        continue

                    copied.append({
                        "archive": archive_name,
                        "member": member,
                        "destination": str(dest_path),
                        "sha256": observed_digest,
                    })
        except (zipfile.BadZipFile, OSError) as exc:
            errors.append(f"Failed reading {archive_name}: {type(exc).__name__}: {exc}")

    return {
        "copied_count": len(copied),
        "errors_count": len(errors),
        "copied": copied,
        "errors": errors,
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Copy reference template files into /Users/wonderland/Wonderland/templates."
    )
    parser.add_argument(
        "--zip-dir",
        type=Path,
        default=Path("/tmp/wonderland-25-zips"),
        help="Directory containing wonderland-runtime-operations.zip and wonderland-testing.zip.",
    )
    parser.add_argument(
        "--templates-dir",
        type=Path,
        default=Path("/Users/wonderland/Wonderland/templates"),
        help="Target templates directory (default: /Users/wonderland/Wonderland/templates).",
    )
    parser.add_argument(
        "--flat",
        action="store_true",
        help="Write directly into --templates-dir instead of <templates-dir>/<archive-stem>/.",
    )
    args = parser.parse_args()

    result = copy_templates(args.zip_dir, args.templates_dir, args.flat)
    for item in cast(list[dict[str, Any]], result["copied"]):
        print(f"COPIED: {item['archive']}:{item['member']} -> {item['destination']} ({item['sha256'][:12]}...)")
    for err in cast(list[str], result["errors"]):
        print(f"ERROR: {err}")

    print(f"Copied: {result['copied_count']} | Errors: {result['errors_count']}")
    if result["errors_count"]:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
