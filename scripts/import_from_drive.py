#!/usr/bin/env python3
"""Stage and import Wonderland artifacts from Google Drive into /Users/wonderland/Wonderland."""

from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import subprocess
from datetime import datetime, timezone
from pathlib import Path

WORKSPACE_ROOT = Path("/Users/wonderland/Wonderland").resolve()
DRIVE_MOUNT = Path(
    "/Users/wonderland/Library/CloudStorage/GoogleDrive-matthewm1384@gmail.com/My Drive/Wonderland"
)
STAGE_DIR = WORKSPACE_ROOT / ".stage" / "drive-import"
BACKUP_ROOT = WORKSPACE_ROOT / ".backups"
EXCLUDED_NAMES = {".DS_Store"}
EXCLUDED_SUFFIXES = {".gdoc"}


def is_importable_file(path: Path) -> bool:
    if not path.is_file():
        return False
    if path.name in EXCLUDED_NAMES:
        return False
    if path.suffix.lower() in EXCLUDED_SUFFIXES:
        return False
    return True


def list_skipped_gdocs(root: Path) -> list[str]:
    if not root.exists():
        return []
    return sorted(
        p.relative_to(root).as_posix()
        for p in root.rglob("*")
        if p.is_file() and p.suffix.lower() in EXCLUDED_SUFFIXES
    )


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def pull_from_drive(source_subpath: str, dry_run: bool) -> Path:
    mount_source = DRIVE_MOUNT / source_subpath
    if dry_run and mount_source.exists():
        return mount_source

    if not dry_run and STAGE_DIR.exists():
        shutil.rmtree(STAGE_DIR)
    STAGE_DIR.mkdir(parents=True, exist_ok=True)

    if mount_source.exists():
        cmd = ["rsync", "-av", "--exclude=.DS_Store", "--exclude=*.gdoc"]
        if dry_run:
            cmd.append("--dry-run")
        cmd.extend([f"{mount_source}/", f"{STAGE_DIR}/"])
        subprocess.run(cmd, check=True)
        return STAGE_DIR

    remote = f"gdrive:Wonderland/{source_subpath}".rstrip("/")
    cmd = ["rclone", "copy", remote, str(STAGE_DIR), "--fast-list", "--exclude", "*.gdoc"]
    if dry_run:
        cmd.append("--dry-run")
    subprocess.run(cmd, check=True)
    return STAGE_DIR


def backup_existing_targets(staged_root: Path, target_root: Path, dry_run: bool) -> Path | None:
    timestamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    backup_dir = BACKUP_ROOT / f"drive-import-{timestamp}"
    backed_up = 0

    for staged_file in sorted(p for p in staged_root.rglob("*") if is_importable_file(p)):
        rel = staged_file.relative_to(staged_root)
        dest_file = (target_root / rel).resolve()
        if target_root not in dest_file.parents and dest_file != target_root:
            raise ValueError(f"Blocked path traversal outside workspace root: {rel}")
        if dest_file.exists():
            backed_up += 1
            if not dry_run:
                bak_target = backup_dir / rel
                bak_target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(dest_file, bak_target)

    return backup_dir if backed_up > 0 else None


def import_staged_files(staged_root: Path, target_root: Path, dry_run: bool) -> list[dict[str, str]]:
    manifest: list[dict[str, str]] = []
    for staged_file in sorted(p for p in staged_root.rglob("*") if is_importable_file(p)):
        rel = staged_file.relative_to(staged_root)
        dest_file = (target_root / rel).resolve()
        if target_root not in dest_file.parents and dest_file != target_root:
            raise ValueError(f"Blocked path traversal outside workspace root: {rel}")

        src_sha = sha256_file(staged_file)
        if not dry_run:
            dest_file.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(staged_file, dest_file)
            dst_sha = sha256_file(dest_file)
            if dst_sha != src_sha:
                raise RuntimeError(f"SHA-256 mismatch after import: {dest_file}")

        manifest.append(
            {
                "relative_path": rel.as_posix(),
                "destination": str(dest_file),
                "sha256": src_sha,
            }
        )
    return manifest


def main() -> int:
    parser = argparse.ArgumentParser(description="Pull and import Wonderland files from Google Drive.")
    parser.add_argument("--source", default="Inbox", help="Subpath inside Drive Wonderland folder (default: Inbox)")
    parser.add_argument("--target-root", type=Path, default=WORKSPACE_ROOT)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    target_root = args.target_root.resolve()
    mount_source = DRIVE_MOUNT / args.source
    scan_root = pull_from_drive(args.source, args.dry_run)
    skipped_gdoc = list_skipped_gdocs(mount_source if mount_source.exists() else scan_root)
    backup_dir = backup_existing_targets(scan_root, target_root, args.dry_run)
    imported = import_staged_files(scan_root, target_root, args.dry_run)

    report = {
        "status": "DRY_RUN" if args.dry_run else "IMPORTED",
        "source_subpath": args.source,
        "target_root": str(target_root),
        "backup_snapshot": str(backup_dir) if backup_dir else None,
        "files_processed": len(imported),
        "files": imported,
        "skipped_gdoc": skipped_gdoc,
    }
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
