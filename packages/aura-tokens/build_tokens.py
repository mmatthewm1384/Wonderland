#!/usr/bin/env python3
"""Compile AURA tokens.json into aura.css and AuraTokens.swift."""

from __future__ import annotations

import argparse
import json
import re
from pathlib import Path
from typing import Any


def to_kebab(name: str) -> str:
    step1 = re.sub(r"([a-z0-9])([A-Z])", r"\1-\2", name)
    return re.sub(r"[^a-zA-Z0-9]+", "-", step1).strip("-").lower()


def to_camel(name: str) -> str:
    parts = re.split(r"[^a-zA-Z0-9]+", name)
    parts = [p for p in parts if p]
    if not parts:
        return "token"
    first = parts[0].lower()
    rest = [p[:1].upper() + p[1:] for p in parts[1:]]
    return "".join([first, *rest])


def flatten_leaves(node: Any, prefix: list[str]) -> list[tuple[list[str], str]]:
    if isinstance(node, dict):
        items: list[tuple[list[str], str]] = []
        for key, value in node.items():
            if key.startswith("$"):
                continue
            items.extend(flatten_leaves(value, [*prefix, key]))
        return items
    if isinstance(node, (str, int, float)):
        return [(prefix, str(node))]
    raise TypeError(f"Unsupported token leaf at {'.'.join(prefix)}: {type(node).__name__}")


def render_css(leaves: list[tuple[list[str], str]], version: str) -> str:
    lines = [
        f"/* Generated from tokens.json (AURA v{version}). Do not edit by hand. */",
        ":root {",
    ]
    for path_parts, val in leaves:
        var_name = "--aura-" + "-".join(to_kebab(p) for p in path_parts)
        lines.append(f"  {var_name}: {val};")
    lines.append("}")
    lines.append("")
    return "\n".join(lines)


def hex_to_swift_rgb(hex_str: str) -> tuple[float, float, float]:
    cleaned = hex_str.strip().lstrip("#")
    if len(cleaned) != 6 or not re.fullmatch(r"[0-9a-fA-F]{6}", cleaned):
        raise ValueError(f"Expected 6-digit hex color, got: {hex_str!r}")
    r = int(cleaned[0:2], 16) / 255.0
    g = int(cleaned[2:4], 16) / 255.0
    b = int(cleaned[4:6], 16) / 255.0
    return (round(r, 4), round(g, 4), round(b, 4))


def render_swift(data: dict[str, Any], version: str) -> str:
    color_leaves = flatten_leaves(data.get("color", {}), [])
    spacing_leaves = flatten_leaves(data.get("spacing", {}), [])
    radius_leaves = flatten_leaves(data.get("radius", {}), [])

    lines = [
        f"// Generated from tokens.json (AURA v{version}). Do not edit by hand.",
        "import SwiftUI",
        "",
        "public enum AuraTokens {",
        "  public enum ColorToken {",
    ]
    for path_parts, val in color_leaves:
        prop_name = to_camel("_".join(path_parts))
        r, g, b = hex_to_swift_rgb(val)
        lines.append(
            f'    public static let {prop_name} = Color(red: {r}, green: {g}, blue: {b}) // {val}'
        )
    lines.append("  }")
    lines.append("")
    lines.append("  public enum SpacingToken {")
    for path_parts, val in spacing_leaves:
        prop_name = to_camel("_".join(path_parts))
        num_val = float(re.sub(r"[^0-9.]", "", val))
        lines.append(f"    public static let {prop_name}: CGFloat = {num_val:g} // {val}")
    lines.append("  }")
    lines.append("")
    lines.append("  public enum RadiusToken {")
    for path_parts, val in radius_leaves:
        prop_name = to_camel("_".join(path_parts))
        num_val = float(re.sub(r"[^0-9.]", "", val))
        lines.append(f"    public static let {prop_name}: CGFloat = {num_val:g} // {val}")
    lines.append("  }")
    lines.append("}")
    lines.append("")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description="Build AURA CSS and Swift tokens.")
    parser.add_argument(
        "--tokens",
        type=Path,
        default=Path(__file__).resolve().parent / "tokens.json",
        help="Path to tokens.json",
    )
    parser.add_argument(
        "--css-out",
        type=Path,
        default=Path(__file__).resolve().parent / "aura.css",
        help="Output path for aura.css",
    )
    parser.add_argument(
        "--swift-out",
        type=Path,
        default=Path(__file__).resolve().parents[1]
        / "WonderlandKit/Sources/AuraDesign/AuraTokens.generated.swift",
        help="Output path for AuraTokens.generated.swift",
    )
    args = parser.parse_args()

    raw = json.loads(args.tokens.read_text(encoding="utf-8"))
    version = str(raw.get("meta", {}).get("version", "1.0.0"))

    all_leaves: list[tuple[list[str], str]] = []
    for section, subtree in raw.items():
        if section in {"$schema", "meta"}:
            continue
        all_leaves.extend(flatten_leaves(subtree, [section]))

    args.css_out.parent.mkdir(parents=True, exist_ok=True)
    args.css_out.write_text(render_css(all_leaves, version), encoding="utf-8")

    if args.swift_out.parent.exists():
        args.swift_out.write_text(render_swift(raw, version), encoding="utf-8")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
