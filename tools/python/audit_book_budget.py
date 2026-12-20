#!/usr/bin/env python3
"""Audit per-chapter word counts and MANIFEST.sha256 diagram quotas."""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

WORD_TARGETS: dict[str, tuple[str, int, int]] = {
    "00-front-matter": ("Front Matter & Epistemic Key", 8, 1600),
    "01-baseline-and-voice": ("Ch. 1 — Baseline & Voice", 18, 5000),
    "02-node-and-cli": ("Ch. 2 — Node & CLI", 22, 6000),
    "03-seed-and-spark": ("Ch. 3 — Seed & Spark", 28, 7600),
    "04-crystal-gem-prism": ("Ch. 4 — Crystal, Gem & PRISM", 26, 7200),
    "05-the-veil": ("Ch. 5 — The Veil", 22, 6000),
    "06-crystal-mesh": ("Ch. 6 — Crystal Mesh", 24, 6500),
    "07-build-and-release-receipts": ("Ch. 7 — Build & Release Receipts", 20, 5400),
    "99-appendices": ("Appendices & Index", 8, 1800),
}

DIAGRAM_QUOTA_TOTAL = 22
WORDS_PER_PAGE_EST = 270
MIN_PAGES = 151
MAX_PAGES = 199


def count_prose_words(md_path: Path) -> int:
    text = md_path.read_text(encoding="utf-8")
    # Strip fenced code blocks and inline image embeds so code/assets don't inflate prose.
    text = re.sub(r"```.*?```", " ", text, flags=re.DOTALL)
    text = re.sub(r"!\[[^\]]*\]\([^)]*\)", " ", text)
    return len(re.findall(r"\b[\w'-]+\b", text))


def parse_manifest(manifest_path: Path) -> tuple[list[tuple[str, str]], list[str]]:
    entries: list[tuple[str, str]] = []
    errors: list[str] = []
    if not manifest_path.exists():
        return entries, [f"MISSING MANIFEST: {manifest_path}"]

    for lineno, raw in enumerate(manifest_path.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split()
        if len(parts) < 2:
            errors.append(f"MANIFEST:{lineno}: malformed line")
            continue
        digest, rel_name = parts[0].lower(), parts[-1]
        if not re.fullmatch(r"[0-9a-f]{64}", digest):
            errors.append(f"MANIFEST:{lineno}: invalid sha256 digest for {rel_name}")
        target = manifest_path.parent / rel_name
        if not target.exists():
            errors.append(f"MANIFEST:{lineno}: missing asset {rel_name}")
        entries.append((digest, rel_name))
    return entries, errors


def main() -> int:
    parser = argparse.ArgumentParser(description="Audit 7-chapter book budget & diagram manifest.")
    parser.add_argument(
        "--root",
        type=Path,
        default=Path("/private/tmp/wonderland-7ch-rebuild"),
        help="Worktree root path",
    )
    parser.add_argument("--strict", action="store_true", help="Exit 1 on budget or quota drift")
    args = parser.parse_args()

    book_dir = args.root / "book-wonderland-7ch"
    chapters_dir = book_dir / "chapters"
    manifest_path = book_dir / "assets" / "diagrams" / "MANIFEST.sha256"

    print(f"Worktree: {args.root}")
    print(f"{'Section':<30} {'Pages':>5} {'Words':>7} {'Target':>7} {'Delta':>8} {'Status'}")
    print("-" * 74)

    total_words = 0
    total_target_words = 0
    total_target_pages = 0
    failures: list[str] = []

    for prefix, (label, pages, target_words) in WORD_TARGETS.items():
        total_target_pages += pages
        total_target_words += target_words
        matches = sorted(chapters_dir.glob(f"{prefix}*.md")) if chapters_dir.exists() else []
        if not matches:
            print(f"{label:<30} {pages:>5} {'0':>7} {target_words:>7} {-target_words:>+8} MISSING")
            failures.append(f"missing chapter file for {prefix}")
            continue
        words = sum(count_prose_words(p) for p in matches)
        total_words += words
        delta = words - target_words
        pct = delta / target_words if target_words else 0.0
        status = "OK" if abs(pct) <= 0.15 else ("HIGH" if pct > 0 else "LOW")
        print(f"{label:<30} {pages:>5} {words:>7} {target_words:>7} {delta:+8} {status}")

    est_pages = round(total_words / WORDS_PER_PAGE_EST) if total_words else 0
    print("-" * 74)
    print(
        f"{'TOTAL':<30} {total_target_pages:>5} {total_words:>7} "
        f"{total_target_words:>7} {total_words - total_target_words:+8} ~{est_pages}p est"
    )

    if not (MIN_PAGES <= est_pages <= MAX_PAGES):
        failures.append(f"estimated pages {est_pages} outside {MIN_PAGES}-{MAX_PAGES}p band")

    entries, manifest_errors = parse_manifest(manifest_path)
    print(f"\nDiagrams (MANIFEST.sha256): {len(entries)}/{DIAGRAM_QUOTA_TOTAL} quota")
    if len(entries) != DIAGRAM_QUOTA_TOTAL:
        failures.append(f"diagram count {len(entries)} != quota {DIAGRAM_QUOTA_TOTAL}")
    failures.extend(manifest_errors)

    for err in failures:
        print(f"WARN: {err}", file=sys.stderr)

    if args.strict and failures:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
