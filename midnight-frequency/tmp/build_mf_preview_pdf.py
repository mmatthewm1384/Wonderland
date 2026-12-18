#!/usr/bin/env python3
"""Compile Midnight Frequency preview PNGs into a single multi-page PDF proof."""

from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image

DEFAULT_ROOT = Path("/Users/wonderland/Wonderland/midnight-frequency")
PREVIEWS_SUBDIR = Path("07-exports/digital/previews")
DEFAULT_OUT = Path("07-exports/digital/mf-01-previews-proof.pdf")

ORDERED_NAMES: tuple[str, ...] = (
    "mf-01-preview-cover-front.png",
    "mf-01-preview-cover-variant-a.png",
    "mf-01-preview-cover-back.png",
    "mf-01-preview-transit-atlas.png",
    "mf-01-preview-p01.png",
    "mf-01-preview-p02.png",
    "mf-01-preview-p03.png",
    "mf-01-preview-p04.png",
    "mf-01-preview-p05.png",
    "mf-01-preview-p06.png",
    "mf-01-preview-p07.png",
    "mf-01-preview-p08.png",
    "mf-01-preview-p09.png",
    "mf-01-preview-p10.png",
    "mf-01-preview-p11.png",
    "mf-01-preview-p12.png",
)

OBSIDIAN_RGB = (7, 8, 11)


def to_rgb_page(img_path: Path) -> Image.Image:
    with Image.open(img_path) as raw:
        rgba = raw.convert("RGBA")
        bg = Image.new("RGBA", rgba.size, (*OBSIDIAN_RGB, 255))
        return Image.alpha_composite(bg, rgba).convert("RGB")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--previews", type=Path, default=DEFAULT_ROOT / PREVIEWS_SUBDIR)
    parser.add_argument("--output", type=Path, default=DEFAULT_ROOT / DEFAULT_OUT)
    parser.add_argument("--strict", action="store_true")
    args = parser.parse_args()

    pages = [args.previews / name for name in ORDERED_NAMES if (args.previews / name).is_file()]
    missing = [name for name in ORDERED_NAMES if not (args.previews / name).is_file()]

    if missing and args.strict:
        raise FileNotFoundError(f"Missing {len(missing)} preview PNG(s): {missing}")
    if not pages:
        raise RuntimeError(f"No preview PNGs found in {args.previews}")

    args.output.parent.mkdir(parents=True, exist_ok=True)
    rgb_pages = [to_rgb_page(p) for p in pages]
    try:
        rgb_pages[0].save(
            args.output,
            format="PDF",
            resolution=300.0,
            save_all=True,
            append_images=rgb_pages[1:],
        )
    finally:
        for im in rgb_pages:
            im.close()

    print(f"[OK] Wrote {len(pages)}-page PDF proof: {args.output} ({args.output.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
