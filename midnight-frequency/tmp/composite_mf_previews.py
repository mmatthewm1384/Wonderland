#!/usr/bin/env python3
"""Composite Midnight Frequency PNG base art with SVG vector/lettering layers."""

from __future__ import annotations

import argparse
import io
from dataclasses import dataclass
from pathlib import Path

ROOT = Path("/Users/wonderland/Wonderland/midnight-frequency")
OUT_SUBDIR = Path("07-exports/digital/previews")

PAGE_W, PAGE_H = 1988, 3075
SPREAD_W, SPREAD_H = 3975, 3075
OBSIDIAN_RGBA = (7, 8, 11, 255)


@dataclass(frozen=True)
class CompositeJob:
    name: str
    out_file: str
    base_png: str
    overlays: tuple[str, ...]
    size: tuple[int, int]
    crop_half: str | None = None


JOBS: tuple[CompositeJob, ...] = (
    CompositeJob("cover-front", "mf-01-preview-cover-front.png", "02-covers/front/mf-01-cover-front-art.png", ("02-covers/front/mf-01-cover-front-type.svg",), (PAGE_W, PAGE_H)),
    CompositeJob("cover-variant-a", "mf-01-preview-cover-variant-a.png", "02-covers/front/mf-01-cover-variant-a.png", ("02-covers/front/mf-01-cover-front-type.svg",), (PAGE_W, PAGE_H)),
    CompositeJob("cover-back", "mf-01-preview-cover-back.png", "02-covers/back/mf-01-cover-back-art.png", ("02-covers/back/mf-01-cover-back-type.svg", "02-covers/back/mf-01-cover-back-barcode.svg"), (PAGE_W, PAGE_H)),
    CompositeJob("transit-atlas", "mf-01-preview-transit-atlas.png", "03-transit-atlas/mf-01-map-base-river.png", ("03-transit-atlas/mf-01-map-vectors.svg", "03-transit-atlas/mf-01-map-annotations.svg"), (SPREAD_W, SPREAD_H)),
    CompositeJob("p01", "mf-01-preview-p01.png", "04-pages/01-old-town/p01-splash-art.png", ("05-lettering-layers/p01-lettering.svg",), (PAGE_W, PAGE_H)),
    CompositeJob("p02", "mf-01-preview-p02.png", "04-pages/01-old-town/p02-handoff-art.png", ("05-lettering-layers/p02-lettering.svg",), (PAGE_W, PAGE_H)),
    CompositeJob("p03", "mf-01-preview-p03.png", "04-pages/01-old-town/p03-alley-node-art.png", ("05-lettering-layers/p03-lettering.svg",), (PAGE_W, PAGE_H)),
    CompositeJob("p04", "mf-01-preview-p04.png", "04-pages/02-burnside-span/p04-05-spread-bridge-river.png", ("05-lettering-layers/p04-lettering.svg",), (PAGE_W, PAGE_H), crop_half="left"),
    CompositeJob("p05", "mf-01-preview-p05.png", "04-pages/02-burnside-span/p04-05-spread-bridge-river.png", ("05-lettering-layers/p05-lettering.svg",), (PAGE_W, PAGE_H), crop_half="right"),
    CompositeJob("p06", "mf-01-preview-p06.png", "04-pages/02-burnside-span/p06-crossing-east-art.png", ("05-lettering-layers/p06-lettering.svg",), (PAGE_W, PAGE_H)),
    CompositeJob("p07", "mf-01-preview-p07.png", "04-pages/03-hawthorne/p07-warm-shift-art.png", ("05-lettering-layers/p07-lettering.svg",), (PAGE_W, PAGE_H)),
    CompositeJob("p08", "mf-01-preview-p08.png", "04-pages/03-hawthorne/p08-synth-coop-drop-art.png", ("05-lettering-layers/p08-lettering.svg",), (PAGE_W, PAGE_H)),
    CompositeJob("p09", "mf-01-preview-p09.png", "04-pages/04-the-pearl/p09-pearl-vertical-art.png", ("05-lettering-layers/p09-lettering.svg",), (PAGE_W, PAGE_H)),
    CompositeJob("p10", "mf-01-preview-p10.png", "04-pages/04-the-pearl/p10-lovejoy-skydeck-art.png", ("05-lettering-layers/p10-lettering.svg",), (PAGE_W, PAGE_H)),
    CompositeJob("p11", "mf-01-preview-p11.png", "04-pages/05-forest-park/p11-wildwood-canopy-art.png", ("05-lettering-layers/p11-lettering.svg",), (PAGE_W, PAGE_H)),
    CompositeJob("p12", "mf-01-preview-p12.png", "04-pages/05-forest-park/p12-final-splash-art.png", ("05-lettering-layers/p12-lettering.svg",), (PAGE_W, PAGE_H)),
)


def load_base(path: Path, size: tuple[int, int], crop_half: str | None, allow_missing: bool):
    from PIL import Image

    if not path.is_file():
        if not allow_missing:
            raise FileNotFoundError(f"Missing base PNG: {path}")
        return Image.new("RGBA", size, OBSIDIAN_RGBA), True

    img = Image.open(path).convert("RGBA")
    if crop_half == "left":
        w, h = img.size
        img = img.crop((0, 0, w // 2, h))
    elif crop_half == "right":
        w, h = img.size
        img = img.crop((w // 2, 0, w, h))

    if img.size != size:
        img = img.resize(size, Image.Resampling.LANCZOS)
    return img, False


def rasterize_svg(svg_path: Path, size: tuple[int, int]):
    import cairosvg
    from PIL import Image

    png_bytes = cairosvg.svg2png(
        url=str(svg_path),
        output_width=size[0],
        output_height=size[1],
    )
    return Image.open(io.BytesIO(png_bytes)).convert("RGBA")


def run(root: Path, apply: bool, allow_missing: bool) -> None:
    out_dir = root / OUT_SUBDIR
    mode = "APPLY" if apply else "DRY-RUN"
    print(f"[{mode}] Root: {root}")
    print(f"[{mode}] Output: {out_dir}")

    if apply:
        out_dir.mkdir(parents=True, exist_ok=True)

    rendered = 0
    skipped = 0

    for job in JOBS:
        base_path = root / job.base_png
        missing_svgs = [ov for ov in job.overlays if not (root / ov).is_file()]
        out_path = out_dir / job.out_file

        if missing_svgs:
            print(f"  [SKIP] {job.name}: missing SVG(s) {missing_svgs}")
            skipped += 1
            continue

        base_exists = base_path.is_file()
        status = "BASE+SVG" if base_exists else ("PLACEHOLDER+SVG" if allow_missing else "MISSING-BASE")
        print(f"  [{status}] {job.name} -> {out_path.relative_to(root)}")

        if not apply:
            continue

        if not base_exists and not allow_missing:
            skipped += 1
            continue

        from PIL import Image

        canvas, _ = load_base(base_path, job.size, job.crop_half, allow_missing)
        for rel_svg in job.overlays:
            overlay = rasterize_svg(root / rel_svg, job.size)
            canvas = Image.alpha_composite(canvas, overlay)

        canvas.save(out_path, format="PNG")
        rendered += 1

    if apply:
        print(f"[OK] Rendered {rendered} preview PNG(s), skipped {skipped}.")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true", help="Write preview PNG files to disk.")
    parser.add_argument("--allow-missing", action="store_true", help="Use #07080B placeholder canvas when base PNGs are missing.")
    parser.add_argument("--root", type=Path, default=ROOT, help="Override project root.")
    args = parser.parse_args()
    run(root=args.root, apply=args.apply, allow_missing=args.allow_missing)


if __name__ == "__main__":
    main()
