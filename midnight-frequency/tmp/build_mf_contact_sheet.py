#!/usr/bin/env python3
"""Generate a 4x4 contact sheet grid of the 16 Midnight Frequency preview PNGs."""

from __future__ import annotations

import argparse
from pathlib import Path

DEFAULT_ROOT = Path("/Users/wonderland/Wonderland/midnight-frequency")
PREVIEWS_SUBDIR = Path("07-exports/digital/previews")
DEFAULT_OUT = Path("07-exports/digital/mf-01-contact-sheet-4x4.png")

ORDERED_ITEMS: tuple[tuple[str, str], ...] = (
    ("COVER FRONT", "mf-01-preview-cover-front.png"),
    ("VARIANT A", "mf-01-preview-cover-variant-a.png"),
    ("COVER BACK", "mf-01-preview-cover-back.png"),
    ("TRANSIT ATLAS", "mf-01-preview-transit-atlas.png"),
    ("P01 — OLD TOWN", "mf-01-preview-p01.png"),
    ("P02 — HANDOFF", "mf-01-preview-p02.png"),
    ("P03 — ALLEY / NODE", "mf-01-preview-p03.png"),
    ("P04 — BURNSIDE L", "mf-01-preview-p04.png"),
    ("P05 — BURNSIDE R", "mf-01-preview-p05.png"),
    ("P06 — CROSSING E", "mf-01-preview-p06.png"),
    ("P07 — HAWTHORNE", "mf-01-preview-p07.png"),
    ("P08 — CO-OP DROP", "mf-01-preview-p08.png"),
    ("P09 — THE PEARL", "mf-01-preview-p09.png"),
    ("P10 — LOVEJOY", "mf-01-preview-p10.png"),
    ("P11 — WILDWOOD", "mf-01-preview-p11.png"),
    ("P12 — SIGNAL CLEAR", "mf-01-preview-p12.png"),
)

OBSIDIAN = (7, 8, 11)
CHARCOAL = (20, 22, 29)
CRIMSON = (176, 0, 64)
OFF_WHITE = (242, 243, 247)
MUTED = (110, 116, 133)


def load_font(size: int):
    from PIL import ImageFont

    for path in (
        "/System/Library/Fonts/Menlo.ttc",
        "/System/Library/Fonts/SFNSMono.ttf",
        "/Library/Fonts/Arial.ttf",
    ):
        if Path(path).is_file():
            try:
                return ImageFont.truetype(path, size=size)
            except OSError:
                continue
    return ImageFont.load_default()


def build_contact_sheet(
    root: Path,
    out_arg: Path,
    apply: bool,
    strict: bool,
    cols: int = 4,
    rows: int = 4,
    cell_w: int = 560,
    cell_h: int = 760,
    gutter: int = 36,
    header_h: int = 120,
    label_h: int = 48,
) -> None:
    from PIL import Image, ImageDraw, ImageOps

    previews_dir = root / PREVIEWS_SUBDIR
    out_path = out_arg if out_arg.is_absolute() else (root / out_arg)
    mode = "APPLY" if apply else "DRY-RUN"

    print(f"[{mode}] Previews dir: {previews_dir}")
    print(f"[{mode}] Output PNG:   {out_path}")

    if not previews_dir.is_dir():
        raise FileNotFoundError(f"Previews directory not found: {previews_dir}")

    missing = [fname for _, fname in ORDERED_ITEMS if not (previews_dir / fname).is_file()]
    present_count = len(ORDERED_ITEMS) - len(missing)
    print(f"  [INFO] Found {present_count}/{len(ORDERED_ITEMS)} preview PNG(s).")
    if missing:
        for fname in missing:
            print(f"    [MISSING] {fname}")
        if strict:
            raise FileNotFoundError(f"Strict mode failed: {len(missing)} preview PNG(s) missing.")

    total_w = gutter + cols * cell_w + (cols - 1) * gutter + gutter
    total_h = header_h + gutter + rows * cell_h + (rows - 1) * gutter + gutter
    print(f"  [INFO] Grid: {cols}x{rows} | Canvas: {total_w}x{total_h} px")

    if not apply:
        print("[DRY-RUN] No file written. Pass --apply to render the contact sheet.")
        return

    sheet = Image.new("RGB", (total_w, total_h), OBSIDIAN)
    draw = ImageDraw.Draw(sheet)

    title_font = load_font(36)
    sub_font = load_font(20)
    label_font = load_font(18)

    draw.rectangle([(0, 0), (total_w, header_h)], fill=CHARCOAL)
    draw.line([(0, header_h), (total_w, header_h)], fill=CRIMSON, width=4)
    draw.text((gutter, 30), "MIDNIGHT FREQUENCY // ISSUE 01 — 4×4 PREVIEW CONTACT SHEET", fill=OFF_WHITE, font=title_font)
    draw.text((gutter, 78), f"PDX CORRIDOR · {present_count}/{len(ORDERED_ITEMS)} FRAMES PRESENT · 00:00–01:40 PST", fill=MUTED, font=sub_font)

    inner_pad = 12
    thumb_max_w = cell_w - inner_pad * 2
    thumb_max_h = cell_h - label_h - inner_pad * 2

    for idx, (label, fname) in enumerate(ORDERED_ITEMS[: cols * rows]):
        r, c = divmod(idx, cols)
        x0 = gutter + c * (cell_w + gutter)
        y0 = header_h + gutter + r * (cell_h + gutter)
        x1, y1 = x0 + cell_w, y0 + cell_h

        draw.rectangle([(x0, y0), (x1, y1)], fill=CHARCOAL, outline=CRIMSON, width=2)

        img_path = previews_dir / fname
        if img_path.is_file():
            with Image.open(img_path) as raw:
                rgba = raw.convert("RGBA")
                bg = Image.new("RGBA", rgba.size, (*OBSIDIAN, 255))
                flattened = Image.alpha_composite(bg, rgba).convert("RGB")
                thumb = ImageOps.contain(flattened, (thumb_max_w, thumb_max_h), method=Image.Resampling.LANCZOS)
                tx = x0 + (cell_w - thumb.width) // 2
                ty = y0 + inner_pad + (thumb_max_h - thumb.height) // 2
                sheet.paste(thumb, (tx, ty))
        else:
            draw.text((x0 + cell_w // 2, y0 + thumb_max_h // 2), "MISSING", fill=CRIMSON, font=sub_font, anchor="mm")

        ly = y1 - label_h
        draw.line([(x0, ly), (x1, ly)], fill=MUTED, width=1)
        draw.text((x0 + 14, ly + 14), f"{idx + 1:02d} · {label}", fill=OFF_WHITE, font=label_font)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, format="PNG")
    print(f"[OK] Wrote contact sheet: {out_path} ({sheet.size[0]}x{sheet.size[1]} px, {out_path.stat().st_size} bytes)")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--dry-run", action="store_true", help="Inspect inputs without writing PNG (default).")
    mode.add_argument("--apply", action="store_true", help="Write the 4x4 contact sheet PNG.")
    parser.add_argument("--strict", action="store_true", help="Fail if any of the 16 preview PNGs are missing.")
    parser.add_argument("--root", type=Path, default=DEFAULT_ROOT, help="Override project root.")
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT, help="Override output PNG path.")
    return parser.parse_args()


if __name__ == "__main__":
    args = parse_args()
    build_contact_sheet(root=args.root, out_arg=args.out, apply=args.apply, strict=args.strict)
