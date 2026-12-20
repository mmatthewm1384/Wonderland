#!/usr/bin/env python3
"""Pre-flight verification of dimensions, aspect ratios, and color modes for Midnight Frequency PNGs."""

from __future__ import annotations

import argparse
import sys
from dataclasses import dataclass
from pathlib import Path

from PIL import Image, UnidentifiedImageError

DEFAULT_ROOT = Path("/Users/wonderland/Wonderland/midnight-frequency")
SINGLE_SIZE: tuple[int, int] = (1988, 3075)
SPREAD_SIZE: tuple[int, int] = (3975, 3075)
ALLOWED_MODES: tuple[str, ...] = ("RGB", "RGBA")
RATIO_TOLERANCE = 0.005


@dataclass(frozen=True)
class AssetSpec:
    rel_path: str
    expected_size: tuple[int, int]
    kind: str


EXPECTED_PNGS: tuple[AssetSpec, ...] = (
    AssetSpec("02-covers/front/mf-01-cover-front-art.png", SINGLE_SIZE, "cover"),
    AssetSpec("02-covers/front/mf-01-cover-variant-a.png", SINGLE_SIZE, "cover"),
    AssetSpec("02-covers/back/mf-01-cover-back-art.png", SINGLE_SIZE, "cover"),
    AssetSpec("03-transit-atlas/mf-01-map-base-river.png", SPREAD_SIZE, "spread"),
    AssetSpec("04-pages/01-old-town/p01-splash-art.png", SINGLE_SIZE, "page"),
    AssetSpec("04-pages/01-old-town/p02-handoff-art.png", SINGLE_SIZE, "page"),
    AssetSpec("04-pages/01-old-town/p03-alley-node-art.png", SINGLE_SIZE, "page"),
    AssetSpec("04-pages/02-burnside-span/p04-05-spread-bridge-river.png", SPREAD_SIZE, "spread"),
    AssetSpec("04-pages/02-burnside-span/p06-crossing-east-art.png", SINGLE_SIZE, "page"),
    AssetSpec("04-pages/03-hawthorne/p07-warm-shift-art.png", SINGLE_SIZE, "page"),
    AssetSpec("04-pages/03-hawthorne/p08-synth-coop-drop-art.png", SINGLE_SIZE, "page"),
    AssetSpec("04-pages/04-the-pearl/p09-pearl-vertical-art.png", SINGLE_SIZE, "page"),
    AssetSpec("04-pages/04-the-pearl/p10-lovejoy-skydeck-art.png", SINGLE_SIZE, "page"),
    AssetSpec("04-pages/05-forest-park/p11-wildwood-canopy-art.png", SINGLE_SIZE, "page"),
    AssetSpec("04-pages/05-forest-park/p12-final-splash-art.png", SINGLE_SIZE, "page"),
)


def run_preflight(root: Path, strict: bool) -> int:
    print(f"[PREFLIGHT] Root: {root}")
    print(f"[PREFLIGHT] Checking {len(EXPECTED_PNGS)} expected base PNGs (modes: {', '.join(ALLOWED_MODES)})")

    present_pass = 0
    missing_count = 0
    issue_count = 0

    for spec in EXPECTED_PNGS:
        full_path = root / spec.rel_path
        exp_w, exp_h = spec.expected_size
        exp_ratio = exp_w / exp_h

        if not full_path.is_file():
            missing_count += 1
            print(f"  [MISSING] {spec.rel_path} (expected {exp_w}x{exp_h})")
            continue

        try:
            with Image.open(full_path) as im:
                im.load()
                w, h = im.size
                mode = im.mode
                dpi = im.info.get("dpi")
        except (UnidentifiedImageError, OSError) as exc:
            issue_count += 1
            print(f"  [CORRUPT] {spec.rel_path}: {exc}")
            continue

        actual_ratio = w / h
        rel_ratio_diff = abs(actual_ratio - exp_ratio) / exp_ratio

        problems: list[str] = []
        if (w, h) != (exp_w, exp_h):
            problems.append(f"size {w}x{h} != {exp_w}x{exp_h}")
        if rel_ratio_diff > RATIO_TOLERANCE:
            problems.append(f"aspect {actual_ratio:.4f} != {exp_ratio:.4f} (diff {rel_ratio_diff:.2%})")
        if mode not in ALLOWED_MODES:
            problems.append(f"mode {mode!r} not in {ALLOWED_MODES}")

        dpi_str = f"dpi={dpi}" if dpi is not None else "dpi=unset"
        if problems:
            issue_count += 1
            print(f"  [FAIL]    {spec.rel_path} ({w}x{h}, mode={mode}, {dpi_str}) -> {'; '.join(problems)}")
        else:
            present_pass += 1
            print(f"  [OK]      {spec.rel_path} ({w}x{h}, mode={mode}, ratio={actual_ratio:.4f}, {dpi_str})")

    present_total = len(EXPECTED_PNGS) - missing_count
    print("-" * 72)
    print(
        f"[SUMMARY] Present: {present_total}/{len(EXPECTED_PNGS)} | "
        f"Passed: {present_pass} | Failed/Corrupt: {issue_count} | Missing: {missing_count}"
    )

    if strict and (missing_count > 0 or issue_count > 0):
        print("[STRICT] Pre-flight check failed.")
        return 1
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=DEFAULT_ROOT, help="Override Midnight Frequency root.")
    parser.add_argument("--strict", action="store_true", help="Exit non-zero if any PNG is missing or fails checks.")
    args = parser.parse_args()
    return run_preflight(root=args.root, strict=args.strict)


if __name__ == "__main__":
    sys.exit(main())
