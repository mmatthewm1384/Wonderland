#!/usr/bin/env python3
"""Pillow-only preview compositor for Midnight Frequency base art and lettering layers."""

from __future__ import annotations

import argparse
import sys
from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageDraw, ImageOps

DEFAULT_ROOT = Path("/Users/wonderland/Wonderland/midnight-frequency")
DEFAULT_PREVIEWS_SUBDIR = Path("07-exports/digital/previews")

SINGLE_SIZE: tuple[int, int] = (1988, 3075)
SPREAD_SIZE: tuple[int, int] = (3975, 3075)
DPI_300: tuple[float, float] = (300.0, 300.0)

OBSIDIAN_RGB: tuple[int, int, int] = (7, 8, 11)
OBSIDIAN_RGBA: tuple[int, int, int, int] = (7, 8, 11, 255)
PANEL_FILL: tuple[int, int, int, int] = (20, 23, 31, 235)
ACCENT_CRIMSON: tuple[int, int, int, int] = (176, 0, 64, 255)
TEXT_MUTED: tuple[int, int, int, int] = (190, 198, 214, 255)
TEXT_BRIGHT: tuple[int, int, int, int] = (242, 245, 250, 255)


@dataclass(frozen=True)
class PreviewSpec:
    slug: str
    preview_name: str
    base_rel: str | None
    lettering_svg_rel: str | None
    canvas_size: tuple[int, int]


PREVIEW_SPECS: tuple[PreviewSpec, ...] = (
    PreviewSpec("cover-front", "mf-01-preview-cover-front.png", "02-covers/front/mf-01-cover-front-art.png", "02-covers/front/mf-01-cover-front-type.svg", SINGLE_SIZE),
    PreviewSpec("cover-variant-a", "mf-01-preview-cover-variant-a.png", "02-covers/front/mf-01-cover-variant-a.png", "02-covers/front/mf-01-cover-front-type.svg", SINGLE_SIZE),
    PreviewSpec("cover-back", "mf-01-preview-cover-back.png", "02-covers/back/mf-01-cover-back-art.png", "02-covers/back/mf-01-cover-back-type.svg", SINGLE_SIZE),
    PreviewSpec("transit-atlas", "mf-01-preview-transit-atlas.png", "03-transit-atlas/mf-01-map-base-river.png", "03-transit-atlas/mf-01-map-annotations.svg", SPREAD_SIZE),
    PreviewSpec("p01", "mf-01-preview-p01.png", "04-pages/01-old-town/p01-splash-art.png", "05-lettering-layers/p01-lettering.svg", SINGLE_SIZE),
    PreviewSpec("p02", "mf-01-preview-p02.png", "04-pages/01-old-town/p02-handoff-art.png", "05-lettering-layers/p02-lettering.svg", SINGLE_SIZE),
    PreviewSpec("p03", "mf-01-preview-p03.png", "04-pages/01-old-town/p03-alley-node-art.png", "05-lettering-layers/p03-lettering.svg", SINGLE_SIZE),
    PreviewSpec("p04", "mf-01-preview-p04.png", "04-pages/02-burnside-span/p04-05-spread-bridge-river.png", "05-lettering-layers/p04-lettering.svg", SINGLE_SIZE),
    PreviewSpec("p05", "mf-01-preview-p05.png", "04-pages/02-burnside-span/p04-05-spread-bridge-river.png", "05-lettering-layers/p05-lettering.svg", SINGLE_SIZE),
    PreviewSpec("p06", "mf-01-preview-p06.png", "04-pages/02-burnside-span/p06-crossing-east-art.png", "05-lettering-layers/p06-lettering.svg", SINGLE_SIZE),
    PreviewSpec("p07", "mf-01-preview-p07.png", "04-pages/03-hawthorne/p07-warm-shift-art.png", "05-lettering-layers/p07-lettering.svg", SINGLE_SIZE),
    PreviewSpec("p08", "mf-01-preview-p08.png", "04-pages/03-hawthorne/p08-synth-coop-drop-art.png", "05-lettering-layers/p08-lettering.svg", SINGLE_SIZE),
    PreviewSpec("p09", "mf-01-preview-p09.png", "04-pages/04-the-pearl/p09-pearl-vertical-art.png", "05-lettering-layers/p09-lettering.svg", SINGLE_SIZE),
    PreviewSpec("p10", "mf-01-preview-p10.png", "04-pages/04-the-pearl/p10-lovejoy-skydeck-art.png", "05-lettering-layers/p10-lettering.svg", SINGLE_SIZE),
    PreviewSpec("p11", "mf-01-preview-p11.png", "04-pages/05-forest-park/p11-wildwood-canopy-art.png", "05-lettering-layers/p11-lettering.svg", SINGLE_SIZE),
    PreviewSpec("p12", "mf-01-preview-p12.png", "04-pages/05-forest-park/p12-final-splash-art.png", "05-lettering-layers/p12-lettering.svg", SINGLE_SIZE),
)


def render_pil_preview(root: Path, spec: PreviewSpec) -> tuple[Image.Image, str]:
    w, h = spec.canvas_size
    canvas = Image.new("RGBA", (w, h), OBSIDIAN_RGBA)
    draw = ImageDraw.Draw(canvas, "RGBA")

    base_path = (root / spec.base_rel) if spec.base_rel else None
    has_base = bool(base_path and base_path.is_file())

    if has_base and base_path is not None:
        with Image.open(base_path) as raw:
            rgba = raw.convert("RGBA")
            if spec.slug == "p04" and rgba.width >= SINGLE_SIZE[0] * 2:
                rgba = rgba.crop((0, 0, SINGLE_SIZE[0], min(rgba.height, SINGLE_SIZE[1])))
            elif spec.slug == "p05" and rgba.width >= SINGLE_SIZE[0] * 2:
                left = rgba.width - SINGLE_SIZE[0]
                rgba = rgba.crop((left, 0, rgba.width, min(rgba.height, SINGLE_SIZE[1])))
            fitted = ImageOps.contain(rgba, (w, h), method=Image.Resampling.LANCZOS)
            ox = (w - fitted.width) // 2
            oy = (h - fitted.height) // 2
            canvas.paste(fitted, (ox, oy), fitted)
        tag = "PIL+BASE"
    else:
        pad_x = max(80, w // 14)
        pad_y = max(140, h // 12)
        draw.rectangle([pad_x, pad_y, w - pad_x, h - pad_y], fill=PANEL_FILL, outline=ACCENT_CRIMSON, width=6)
        draw.line([(pad_x, pad_y), (w - pad_x, h - pad_y)], fill=(45, 50, 64, 180), width=3)
        draw.line([(w - pad_x, pad_y), (pad_x, h - pad_y)], fill=(45, 50, 64, 180), width=3)

        title_y = h // 2 - 90
        draw.text((pad_x + 48, title_y), f"MIDNIGHT FREQUENCY // {spec.slug.upper()}", fill=TEXT_BRIGHT)
        draw.text((pad_x + 48, title_y + 42), f"Canvas: {w}x{h} @ 300 DPI (PIL fallback)", fill=TEXT_MUTED)
        if spec.base_rel:
            draw.text((pad_x + 48, title_y + 84), f"Missing base art: {spec.base_rel}", fill=TEXT_MUTED)
        if spec.lettering_svg_rel:
            svg_present = (root / spec.lettering_svg_rel).is_file()
            draw.text(
                (pad_x + 48, title_y + 126),
                f"Vector layer: {spec.lettering_svg_rel} ({'present' if svg_present else 'absent'})",
                fill=TEXT_MUTED,
            )
        tag = "PIL-PLACEHOLDER"

    badge_h = 56
    draw.rectangle([0, 0, w, badge_h], fill=(12, 14, 20, 220))
    draw.rectangle([0, badge_h - 4, w, badge_h], fill=ACCENT_CRIMSON)
    draw.text((24, 18), f"{spec.preview_name}  [{tag}]", fill=TEXT_BRIGHT)

    return canvas.convert("RGB"), tag


def run(root: Path, out_dir: Path, apply: bool, allow_missing: bool) -> int:
    mode_label = "APPLY" if apply else "DRY-RUN"
    print(f"[{mode_label}] Root: {root}")
    print(f"[{mode_label}] Output: {out_dir}")

    missing_bases: list[str] = []
    for spec in PREVIEW_SPECS:
        if spec.base_rel and not (root / spec.base_rel).is_file():
            missing_bases.append(f"{spec.slug}: {spec.base_rel}")

    if missing_bases and not allow_missing:
        print(f"[ERROR] {len(missing_bases)} base PNG(s) missing (pass --allow-missing to render placeholders):")
        for entry in missing_bases:
            print(f"  - {entry}")
        return 1

    if apply:
        out_dir.mkdir(parents=True, exist_ok=True)

    rendered = 0
    for spec in PREVIEW_SPECS:
        dest = out_dir / spec.preview_name
        img, tag = render_pil_preview(root=root, spec=spec)
        try:
            print(f"  [{tag}] {spec.slug} -> {dest}")
            if apply:
                img.save(dest, format="PNG", dpi=DPI_300)
                rendered += 1
        finally:
            img.close()

    print(
        f"[OK] {'Rendered' if apply else 'Planned'} {len(PREVIEW_SPECS)} PIL preview PNG(s) "
        f"(missing base slots: {len(missing_bases)}, written: {rendered})."
    )
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    mode_group = parser.add_mutually_exclusive_group()
    mode_group.add_argument("--dry-run", action="store_true", help="Preview plan without writing files (default).")
    mode_group.add_argument("--apply", action="store_true", help="Write composited preview PNG files.")
    parser.add_argument("--allow-missing", action="store_true", help="Render placeholder frames when base PNGs are absent.")
    parser.add_argument("--root", type=Path, default=DEFAULT_ROOT, help="Override Midnight Frequency project root.")
    parser.add_argument("--out-dir", type=Path, default=None, help="Override preview output directory.")
    args = parser.parse_args()

    out_dir = args.out_dir if args.out_dir is not None else (args.root / DEFAULT_PREVIEWS_SUBDIR)
    return run(root=args.root, out_dir=out_dir, apply=args.apply, allow_missing=args.allow_missing)


if __name__ == "__main__":
    sys.exit(main())
