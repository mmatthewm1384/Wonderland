#!/usr/bin/env python3
import hashlib
import json
import os
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageOps


def process_icon(input_path: str, output_dir: str):
    if not os.path.exists(input_path):
        print(f"[ERROR] Source image not found: {input_path}")
        sys.exit(1)

    os.makedirs(output_dir, exist_ok=True)
    target_png = os.path.join(output_dir, "AppIcon-1024.png")
    manifest_path = os.path.join(output_dir, "Contents.json")

    with Image.open(input_path) as raw_img:
        img = ImageOps.exif_transpose(raw_img)
        width, height = img.size
        min_dim = min(width, height)
        left = (width - min_dim) // 2
        top = (height - min_dim) // 2
        cropped = img.crop((left, top, left + min_dim, top + min_dim))
        resized = cropped.resize((1024, 1024), Image.Resampling.LANCZOS)

        if resized.mode in ("RGBA", "LA") or (resized.mode == "P" and "transparency" in resized.info):
            background = Image.new("RGB", (1024, 1024), (5, 7, 10))
            rgba_img = resized.convert("RGBA")
            background.paste(rgba_img, (0, 0), rgba_img)
            final_img = background
        else:
            final_img = resized.convert("RGB")

        final_img.save(target_png, format="PNG", optimize=True)

    manifest = {
        "images": [
            {"idiom": "universal", "platform": "ios", "size": "1024x1024", "filename": "AppIcon-1024.png"},
            {"idiom": "universal", "platform": "ios", "appearances": [{"appearance": "luminosity", "value": "dark"}], "size": "1024x1024", "filename": "AppIcon-1024.png"},
            {"idiom": "universal", "platform": "ios", "appearances": [{"appearance": "luminosity", "value": "tinted"}], "size": "1024x1024", "filename": "AppIcon-1024.png"},
        ],
        "info": {"author": "xcode", "version": 1},
    }
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)

    digest = hashlib.sha256(Path(target_png).read_bytes()).hexdigest()
    print(f"[+] SHA-256: {digest}")
    try:
        sips_out = subprocess.check_output(["sips", "-g", "pixelWidth", "-g", "pixelHeight", "-g", "hasAlpha", target_png], text=True)
        print(sips_out.strip())
    except Exception as exc:
        print(f"[!] sips skipped: {exc}")

if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("Usage: python3 prepare_appicon.py <source_image> <output_appiconset_dir>")
        sys.exit(1)
    process_icon(sys.argv[1], sys.argv[2])
