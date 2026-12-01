#!/usr/bin/env python3
"""Copy reference templates into scaffolded skill directories."""

from __future__ import annotations

import argparse
import hashlib
import json
import shutil
from pathlib import Path

TEMPLATE_MAP: dict[str, tuple[str, ...]] = {
    "11": (
        "wonderland-testing/test-plan-template.md",
        "wonderland-testing/outcomes-and-evidence.md",
    ),
    "12": (
        "wonderland-testing/test-plan-template.md",
    ),
    "13": (
        "wonderland-testing/outcomes-and-evidence.md",
    ),
    "15": (
        "wonderland-runtime-operations/lifecycle-runbook-template.md",
        "wonderland-runtime-operations/state-and-recovery.md",
    ),
}


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Copy reference templates into scaffolded skill directories."
    )
    parser.add_argument(
        "--registry",
        type=Path,
        default=Path("/Users/wonderland/Wonderland/registry/gemini-skills-v1.json"),
    )
    parser.add_argument(
        "--templates-dir",
        type=Path,
        default=Path("/Users/wonderland/Wonderland/templates"),
    )
    parser.add_argument(
        "--target-root",
        type=Path,
        default=Path("/Users/wonderland/Wonderland"),
    )
    parser.add_argument(
        "--ids",
        nargs="+",
        default=["11", "12", "13", "15"],
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
    )
    args = parser.parse_args()

    registry = json.loads(args.registry.read_text(encoding="utf-8"))
    by_id = {f"{int(s['id']):02d}": s for s in registry.get("skills", [])}
    target_resolved = args.target_root.resolve()

    copied: list[dict[str, str]] = []
    errors: list[str] = []

    for raw_id in args.ids:
        sid = f"{int(raw_id):02d}"
        skill = by_id.get(sid)
        if not skill:
            errors.append(f"Skill ID {sid} not found in registry")
            continue

        pkg_dir = args.target_root / f"wonderland-{skill['slug']}"
        if not (pkg_dir / "SKILL.md").is_file():
            errors.append(f"Scaffolded SKILL.md missing for ID {sid}: {pkg_dir / 'SKILL.md'}")
            continue

        refs_dir = (pkg_dir / "references").resolve()
        if refs_dir != target_resolved and target_resolved not in refs_dir.parents:
            errors.append(f"Blocked unsafe destination path: {refs_dir}")
            continue

        for rel_tpl in TEMPLATE_MAP.get(sid, ()):
            src = args.templates_dir / rel_tpl
            if not src.is_file():
                errors.append(f"Missing source template: {src}")
                continue
            dst = refs_dir / src.name
            expected = sha256_file(src)

            if not args.dry_run:
                refs_dir.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(src, dst)
                observed = sha256_file(dst)
                if observed != expected:
                    errors.append(f"Digest mismatch on {dst}: expected {expected}, got {observed}")
                    continue

            copied.append({
                "id": sid,
                "source": str(src),
                "destination": str(dst),
                "sha256": expected,
            })

    print(json.dumps({
        "dry_run": args.dry_run,
        "copied_count": len(copied),
        "errors_count": len(errors),
        "copied": copied,
        "errors": errors,
    }, indent=2))
    if errors:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
