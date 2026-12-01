#!/usr/bin/env python3
"""Extract the 23 bound skill .zip archives into /Users/wonderland/Wonderland with SHA-256 checks."""

from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import zipfile
from pathlib import Path


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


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


def safe_extract_zip(zip_path: Path, dest_dir: Path) -> list[Path]:
    extracted_files: list[Path] = []
    dest_resolved = dest_dir.resolve()
    with zipfile.ZipFile(zip_path, "r") as zf:
        for member in zf.infolist():
            if member.is_dir():
                continue
            target_path = (dest_dir / member.filename).resolve()
            if target_path != dest_resolved and dest_resolved not in target_path.parents:
                raise ValueError(f"Unsafe zip member path blocked: {member.filename} in {zip_path.name}")
            target_path.parent.mkdir(parents=True, exist_ok=True)
            with zf.open(member, "r") as src, target_path.open("wb") as dst:
                shutil.copyfileobj(src, dst)
            extracted_files.append(target_path)
    return extracted_files


def extract_bound_zips(
    registry_path: Path,
    zip_dir: Path,
    target_root: Path,
    dry_run: bool,
) -> dict:
    registry = json.loads(registry_path.read_text(encoding="utf-8"))
    skills = registry.get("skills", [])

    bound_count = 0
    extracted_count = 0
    verified_count = 0
    errors: list[str] = []

    for skill in skills:
        sid = f"{int(skill['id']):02d}"
        skill["id"] = sid
        archive_meta = skill.get("archive_source")
        if not archive_meta:
            skill.setdefault("repo_persistence", "MISSING")
            skill["checksum_sha256"] = compute_record_digest(skill)
            continue

        bound_count += 1
        archive_name = archive_meta["archive_name"]
        expected_archive_sha = archive_meta.get("archive_sha256", "")
        zip_path = zip_dir / archive_name

        if not zip_path.is_file():
            err = f"Skill {sid} ({archive_name}): missing zip at {zip_path}"
            errors.append(err)
            skill["validation_status"] = "BLOCKED"
            skill["checksum_sha256"] = compute_record_digest(skill)
            continue

        observed_archive_sha = sha256_file(zip_path)
        if expected_archive_sha and observed_archive_sha != expected_archive_sha:
            err = (
                f"Skill {sid} ({archive_name}): archive sha256 mismatch "
                f"(expected {expected_archive_sha}, got {observed_archive_sha})"
            )
            errors.append(err)
            skill["validation_status"] = "FAIL"
            skill["checksum_sha256"] = compute_record_digest(skill)
            continue

        if dry_run:
            continue

        written_files = safe_extract_zip(zip_path, target_root)
        extracted_count += 1

        # Read-back verification: confirm every extracted file exists and compute digests
        file_digests: dict[str, str] = {}
        all_ok = True
        for fpath in sorted(written_files):
            if not fpath.is_file():
                all_ok = False
                errors.append(f"Skill {sid} ({archive_name}): read-back missing {fpath}")
                continue
            rel = str(fpath.relative_to(target_root))
            file_digests[rel] = sha256_file(fpath)

        if all_ok and file_digests:
            verified_count += 1
            skill["repo_persistence"] = "PERSISTED"
            skill["extracted_artifacts"] = {
                "target_root": str(target_root),
                "archive_name": archive_name,
                "archive_sha256_verified": observed_archive_sha,
                "files": file_digests,
            }
            if skill.get("lifecycle_state") == "PROPOSED":
                skill["lifecycle_state"] = "IMPLEMENTED"
            skill["validation_status"] = "EXECUTED"
        else:
            skill["repo_persistence"] = "MISSING"
            skill["validation_status"] = "FAIL"

        # Never auto-approve
        skill.setdefault("approval_status", "UNAPPROVED")
        skill["checksum_sha256"] = compute_record_digest(skill)

    registry["extraction_meta"] = {
        "zip_dir": str(zip_dir),
        "target_root": str(target_root),
        "dry_run": dry_run,
        "bound_skills_seen": bound_count,
        "archives_extracted": extracted_count,
        "archives_verified_persisted": verified_count,
        "errors_count": len(errors),
        "errors": errors,
    }
    return registry


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Verify and extract the 23 bound skill .zip archives into /Users/wonderland/Wonderland."
    )
    parser.add_argument(
        "--registry",
        type=Path,
        default=Path("/Users/wonderland/Wonderland/registry/gemini-skills-v1.json"),
    )
    parser.add_argument(
        "--zip-dir",
        type=Path,
        default=Path("/tmp/wonderland-25-zips"),
    )
    parser.add_argument(
        "--target-root",
        type=Path,
        default=Path("/Users/wonderland/Wonderland"),
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Check zip existence and SHA-256 digests without extracting or modifying registry.",
    )
    args = parser.parse_args()

    updated = extract_bound_zips(args.registry, args.zip_dir, args.target_root, args.dry_run)
    if not args.dry_run:
        args.registry.write_text(json.dumps(updated, indent=2) + "\n", encoding="utf-8")

    meta = updated["extraction_meta"]
    print(
        f"Bound seen: {meta['bound_skills_seen']} | Extracted: {meta['archives_extracted']} | "
        f"Persisted & verified: {meta['archives_verified_persisted']} | Errors: {meta['errors_count']}"
    )
    for err in meta["errors"]:
        print("ERROR:", err)


if __name__ == "__main__":
    main()
