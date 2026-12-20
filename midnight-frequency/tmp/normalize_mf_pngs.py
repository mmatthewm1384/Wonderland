#!/usr/bin/env python3
"""Normalize Midnight Frequency base PNGs to exact canvas dimensions and RGB/RGBA modes."""

from __future__ import annotations

import argparse
import shutil
from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageOps

DEFAULT_ROOT = Path("/Users/wonderland/Wonderland/midnight-frequency")
SINGLE_SIZE: tuple[int, int] = (1988, 3075)
SPREAD_SIZE: tuple[int, int] = (3975, 3075)
DPI_300: tuple[float, float] = (300.0, 300.0)

OBSIDIAN_RGB: tuple[int, int, int] = (7, 8, 11)
OBSIDIAN_RGBA: tuple[int, int, int, int] = (7, 8, 11, 255)


@dataclass(frozen=True)
class TargetSpec:
    rel_path: str
    size: tuple[int, int]


BASE_PNG_SPECS: tuple[TargetSpec, ...] = (
    TargetSpec("02-covers/front/mf-01-cover-front-art.png", SINGLE_SIZE),
    TargetSpec("02-covers/front/mf-01-cover-variant-a.png", SINGLE_SIZE),
    TargetSpec("02-covers/back/mf-01-cover-back-art.png", SINGLE_SIZE),
    TargetSpec("03-transit-atlas/mf-01-map-base-river.png", SPREAD_SIZE),
    TargetSpec("04-pages/01-old-town/p01-splash-art.png", SINGLE_SIZE),
    TargetSpec("04-pages/01-old-town/p02-handoff-art.png", SINGLE_SIZE),
    TargetSpec("04-pages/01-old-town/p03-alley-node-art.png", SINGLE_SIZE),
    TargetSpec("04-pages/02-burnside-span/p04-05-spread-bridge-river.png", SPREAD_SIZE),
    TargetSpec("04-pages/02-burnside-span/p06-crossing-east-art.png", SINGLE_SIZE),
    TargetSpec("04-pages/03-hawthorne/p07-warm-shift-art.png", SINGLE_SIZE),
    TargetSpec("04-pages/03-hawthorne/p08-synth-coop-drop-art.png", SINGLE_SIZE),
    TargetSpec("04-pages/04-the-pearl/p09-pearl-vertical-art.png", SINGLE_SIZE),
    TargetSpec("04-pages/04-the-pearl/p10-lovejoy-skydeck-art.png", SINGLE_SIZE),
    TargetSpec("04-pages/05-forest-park/p11-wildwood-canopy-art.png", SINGLE_SIZE),
    TargetSpec("04-pages/05-forest-park/p12-final-splash-art.png", SINGLE_SIZE),
)


def normalize_image(src_path: Path, target_size: tuple[int, int], out_mode: str) -> tuple[Image.Image, str]:
    with Image.open(src_path) as raw:
        raw.load()
        has_alpha = raw.mode in ("RGBA", "LA") or ("transparency" in raw.info)
        final_mode = out_mode if out_mode != "auto" else ("RGBA" if has_alpha else "RGB")

        if final_mode == "RGBA":
            work = raw.convert("RGBA")
            fitted = ImageOps.contain(work, target_size, method=Image.Resampling.LANCZOS)
            canvas = Image.new("RGBA", target_size, OBSIDIAN_RGBA)
            ox = (target_size[0] - fitted.width) // 2
            oy = (target_size[1] - fitted.height) // 2
            canvas.paste(fitted, (ox, oy), fitted)
            return canvas, final_mode

        rgba_work = raw.convert("RGBA")
        bg = Image.new("RGBA", rgba_work.size, OBSIDIAN_RGBA)
        flattened = Image.alpha_composite(bg, rgba_work).convert("RGB")
        fitted = ImageOps.contain(flattened, target_size, method=Image.Resampling.LANCZOS)
        canvas = Image.new("RGB", target_size, OBSIDIAN_RGB)
        ox = (target_size[0] - fitted.width) // 2
        oy = (target_size[1] - fitted.height) // 2
        canvas.paste(fitted, (ox, oy))
        return canvas, final_mode


def run(
    root: Path,
    apply: bool,
    out_mode: str,
    out_dir: Path | None,
    backup_dir: Path | None,
) -> None:
    mode_tag = "APPLY" if apply else "DRY-RUN"
    print(f"[{mode_tag}] Root: {root} | Mode policy: {out_mode}")

    present = 0
    missing = 0
    changed = 0
    already_exact = 0

    for spec in BASE_PNG_SPECS:
        src_path = root / spec.rel_path
        if not src_path.is_file():
            missing += 1
            print(f"  [MISSING] {spec.rel_path} (target {spec.size[0]}x{spec.size[1]})")
            continue

        present += 1
        dest_path = (out_dir / spec.rel_path) if out_dir else src_path

        with Image.open(src_path) as probe:
            orig_size = probe.size
            orig_mode = probe.mode

        expected_mode = (
            out_mode
            if out_mode in ("RGB", "RGBA")
            else ("RGBA" if orig_mode in ("RGBA", "LA") else "RGB")
        )
        needs_work = (orig_size != spec.size) or (orig_mode != expected_mode) or (out_dir is not None)

        if not needs_work:
            already_exact += 1
            print(f"  [EXACT]   {spec.rel_path} ({orig_size[0]}x{orig_size[1]}, {orig_mode})")
            continue

        changed += 1
        print(
            f"  [NORM]    {spec.rel_path}: {orig_size[0]}x{orig_size[1]} ({orig_mode}) "
            f"-> {spec.size[0]}x{spec.size[1]} ({expected_mode}) @ {dest_path}"
        )

        if not apply:
            continue

        if backup_dir is not None and out_dir is None:
            bak_path = backup_dir / spec.rel_path
            bak_path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src_path, bak_path)

        normalized, _ = normalize_image(src_path, spec.size, out_mode)
        dest_path.parent.mkdir(parents=True, exist_ok=True)
        normalized.save(dest_path, format="PNG", dpi=DPI_300)
        normalized.close()

    print("-" * 72)
    print(
        f"[SUMMARY] Present: {present}/{len(BASE_PNG_SPECS)} | "
        f"Exact: {already_exact} | Normalized: {changed} | Missing: {missing}"
    )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    mode_group = parser.add_mutually_exclusive_group()
    mode_group.add_argument("--dry-run", action="store_true", help="Inspect without writing files (default).")
    mode_group.add_argument("--apply", action="store_true", help="Write normalized PNG files.")
    parser.add_argument(
        "--mode",
        choices=("auto", "RGB", "RGBA"),
        default="auto",
        help="Target color mode ('auto' preserves alpha if present, otherwise RGB).",
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=None,
        help="Optional output root instead of overwriting source PNGs in place.",
    )
    parser.add_argument(
        "--backup-dir",
        type=Path,
        default=None,
        help="Optional backup directory when normalizing in place with --apply.",
    )
    parser.add_argument("--root", type=Path, default=DEFAULT_ROOT, help="Override project root.")
    args = parser.parse_args()
    run(
        root=args.root,
        apply=args.apply,
        out_mode=args.mode,
        out_dir=args.out_dir,
        backup_dir=args.backup_dir,
    )


if __name__ == "__main__":
    main()
