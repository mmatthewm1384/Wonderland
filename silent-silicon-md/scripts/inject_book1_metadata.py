#!/usr/bin/env python3
"""Idempotent metadata, blurb, and closing-arc injector for Silent Silicon (Book 1)."""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import os
import re
import sys
import tempfile
from pathlib import Path

START_MARKER = "<!-- SILENT_SILICON_BOOK1_INJECT_START -->"
END_MARKER = "<!-- SILENT_SILICON_BOOK1_INJECT_END -->"

FRONT_MATTER_CANDIDATES = [
    "00-front-matter-preface.md",
    "00-front-matter-preface-V2.md",
    "00-front-matter-preface-V1.md",
    "front-matter.md",
]

CLOSING_CHAPTER_CANDIDATES = [
    "chapters/10-shared-table-zero-daemon-restraint.md",
    "chapters/10-end-to-end-capstone-and-case-studies-V4.md",
    "chapters/10-end-to-end-capstone-and-case-studies-V3.md",
    "chapters/10-end-to-end-capstone-and-case-studies.md",
]

FRONT_MATTER_BLOCK = f"""{START_MARKER}
# Silent Silicon: Zero-Daemon Systems on Apple Silicon

Copyright © 2026 Matthew Ross Mahaney. All rights reserved.

Workspace Root: `/Users/wonderland/Wonderland`
Closing Arc: `shared_connection`
Epistemic Standard: `KNOWN` | `INFERRED` | `PROPOSED` | `UNKNOWN`

## Colophon

Written and compiled on Apple Silicon macOS using on-demand Zsh, Rust, Python,
and Pandoc build contracts without persistent background daemons.

Visual & Design Tokens:
- Obsidian Ground: `#05070A`
- Crimson Focal Accent: `#B00040`
- Violet Marginalia: `#AA00FF`
- Cyan Structural Sightlines: `#00F0FF`
- Emerald Verification Markers: `#00FF66`
- Back-Panel Reference Artwork: `silent-silicone-artwork.png`

## Storefront Metadata, Blurb & Classification

- **Primary BISAC:** `COM011000` — COMPUTERS / Computer Architecture
- **Secondary BISAC:** `COM046020` — COMPUTERS / Operating Systems / Mac OS
- **Tertiary BISAC:** `COM049000` — COMPUTERS / Systems Architecture / Distributed Systems & Computing
- **Keywords:** `apple silicon systems programming`, `zero daemon architecture`, `vfkit arm64 microvm`, `rust spsc ring buffer`, `merkle dag content addressed`, `macos cli reproducible build`, `ephemeral microvm debian`

### Back-Cover Blurb

> **What if your system only ran when called—and left zero background baggage behind?**
>
> Modern engineering stacks routinely accumulate silent background daemons, resident agents, and sprawling state that complicate debugging and recovery. *Silent Silicon: Zero-Daemon Systems on Apple Silicon* shows how to design systems around explicit invocation, hardware-aware primitives, and clean state boundaries.
>
> Combining Apple Silicon measurements, `vfkit` ARM64 micro-VMs, lock-free SPSC rings, Merkle-DAG provenance, and reproducible Zsh/Rust/Pandoc build contracts, this guide pairs systems engineering rigor with epistemic honesty—labeling verified results as `KNOWN` and unexecuted checks as `UNKNOWN`. Built to run quietly until needed, it leaves room for focused craft and an open shared table.
{END_MARKER}
"""

CLOSING_ARC_BLOCK = f"""{START_MARKER}
## Shared-Table & Zero-Daemon Restraint Note (`shared_connection`)

Rather than ending in solitary fortification, a steady local floor and verified storage boundaries make room for an open, shared table—where trust replaces constant vigilance and distance does not rely on opaque middlemen.
{END_MARKER}
"""


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def resolve_target(root: Path, explicit: str | None, candidates: list[str], create_if_missing: bool) -> Path | None:
    if explicit:
        candidate = root / explicit
        if candidate.is_file():
            return candidate
        if create_if_missing:
            return candidate
        raise FileNotFoundError(f"Target Markdown file missing: {candidate}")

    for rel in candidates:
        candidate = root / rel
        if candidate.is_file():
            return candidate

    chapters_dir = root / "chapters"
    if chapters_dir.is_dir():
        matches = sorted(chapters_dir.glob("10-*.md"))
        if matches:
            return matches[0]

    if create_if_missing:
        return root / candidates[0]
    return None


def splice_block(original_text: str, block: str, position: str) -> str:
    pattern = re.compile(
        rf"{re.escape(START_MARKER)}.*?{re.escape(END_MARKER)}\n?",
        flags=re.DOTALL,
    )
    cleaned_block = block.strip() + "\n"
    if pattern.search(original_text):
        return pattern.sub(cleaned_block, original_text, count=1)
    if position == "prepend":
        stripped = original_text.lstrip("\n")
        return f"{cleaned_block}\n{stripped}" if stripped else cleaned_block
    stripped = original_text.rstrip("\n")
    return f"{stripped}\n\n{cleaned_block}" if stripped else cleaned_block


def atomic_write_with_backup(target: Path, new_text: str, backup_dir: Path | None) -> str:
    new_bytes = new_text.encode("utf-8")
    after_digest = sha256_bytes(new_bytes)

    if target.is_file():
        raw_bytes = target.read_bytes()
        before_digest = sha256_bytes(raw_bytes)
        if before_digest == after_digest:
            return f"UNCHANGED {target} (sha256={before_digest[:12]})"

        stamp = dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
        bak_parent = backup_dir if backup_dir is not None else target.parent
        bak_parent.mkdir(parents=True, exist_ok=True)
        bak_path = bak_parent / f"{target.name}.{stamp}.bak"
        bak_path.write_bytes(raw_bytes)
        before_label = before_digest[:12]
        bak_label = bak_path.name
    else:
        target.parent.mkdir(parents=True, exist_ok=True)
        before_label = "NEW"
        bak_label = "none"

    fd, tmp_name = tempfile.mkstemp(prefix=f".{target.name}.", dir=str(target.parent))
    tmp_path = Path(tmp_name)
    try:
        with os.fdopen(fd, "wb") as handle:
            handle.write(new_bytes)
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(tmp_path, target)
    except Exception:
        if tmp_path.exists():
            tmp_path.unlink()
        raise

    return f"UPDATED {target} (bak={bak_label}, before={before_label}, after={after_digest[:12]})"


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Inject Book 1 (Silent Silicon) front-matter/metadata and closing arc."
    )
    parser.add_argument(
        "--root",
        type=Path,
        default=Path("/Users/wonderland/Wonderland/silent-silicon-md"),
        help="Path to Silent Silicon Markdown workspace directory.",
    )
    parser.add_argument(
        "--front-matter-file",
        type=str,
        default=None,
        help="Explicit relative file under --root for front-matter/metadata injection (auto-detects V2/V1 if omitted).",
    )
    parser.add_argument(
        "--closing-file",
        type=str,
        default=None,
        help="Explicit relative file under --root for Shared-Table closing note (auto-detects Chapter 10 if omitted).",
    )
    parser.add_argument(
        "--create-if-missing",
        action="store_true",
        help="Create the front-matter file if no existing preface/front-matter file is found.",
    )
    parser.add_argument(
        "--backup-dir",
        type=Path,
        default=None,
        help="Optional directory for .bak snapshots (defaults alongside each target file).",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Preview changes and digests without writing backups or modifying files.",
    )
    return parser.parse_args(argv)


def main(argv: list[str]) -> int:
    args = parse_args(argv)
    root = args.root.resolve()
    if not root.is_dir():
        print(f"ERROR: Workspace directory not found: {root}", file=sys.stderr)
        return 1

    try:
        front_path = resolve_target(
            root,
            args.front_matter_file,
            FRONT_MATTER_CANDIDATES,
            create_if_missing=args.create_if_missing,
        )
    except FileNotFoundError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    if front_path is None:
        print(
            f"ERROR: No front-matter file found in {root} (checked: {', '.join(FRONT_MATTER_CANDIDATES)}). "
            "Pass --create-if-missing or --front-matter-file <path>.",
            file=sys.stderr,
        )
        return 1

    closing_path = resolve_target(
        root,
        args.closing_file,
        CLOSING_CHAPTER_CANDIDATES,
        create_if_missing=False,
    )

    targets: list[tuple[Path, str, str]] = [(front_path, FRONT_MATTER_BLOCK, "prepend")]
    if closing_path is not None and closing_path.is_file():
        targets.append((closing_path, CLOSING_ARC_BLOCK, "append"))

    for path, block, pos in targets:
        current_text = path.read_text(encoding="utf-8") if path.is_file() else ""
        updated_text = splice_block(current_text, block, pos)
        before_hash = sha256_bytes(current_text.encode("utf-8")) if path.is_file() else "NEW"
        after_hash = sha256_bytes(updated_text.encode("utf-8"))

        if args.dry_run:
            status = "NOOP" if before_hash == after_hash else "WOULD_UPDATE"
            before_short = before_hash if before_hash == "NEW" else before_hash[:12]
            print(f"[DRY-RUN] {status} {path} (before={before_short}, after={after_hash[:12]})")
        else:
            result = atomic_write_with_backup(path, updated_text, args.backup_dir)
            print(result)

    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
