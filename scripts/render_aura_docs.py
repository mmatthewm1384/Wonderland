#!/usr/bin/env python3
"""Render symmetric AURA 1200x675 SVG artifacts for governed Wonderland docs."""

from __future__ import annotations

import argparse
import hashlib
import html
import re
import sys
import textwrap
from pathlib import Path

WORKSPACE_ROOT = Path("/Users/Wonderland/wonderland").resolve()
DEFAULT_DOCS_ROOT = WORKSPACE_ROOT / "docs"
DEFAULT_OUT_DIR = DEFAULT_DOCS_ROOT / "visual" / "out"

TAG_RE = re.compile(r"\[(KNOWN|INFERRED|PROPOSED|UNKNOWN)\]")
NORMATIVE_RE = re.compile(r"\b(MUST|MUST NOT|SHALL)\b")

TAG_COLORS = {
    "KNOWN": "#00FF66",
    "PROPOSED": "#AA00FF",
    "INFERRED": "#00F0FF",
    "UNKNOWN": "#B00040",
}


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def resolve_within_workspace(raw_path: Path, workspace_root: Path) -> Path:
    resolved = raw_path.resolve() if raw_path.is_absolute() else (workspace_root / raw_path).resolve()
    resolved.relative_to(workspace_root)
    return resolved


def parse_doc(path: Path) -> tuple[dict[str, str], str]:
    raw = path.read_text(encoding="utf-8")
    fm: dict[str, str] = {}
    match = re.match(r"^---\n(.*?)\n---\n?", raw, flags=re.DOTALL)
    if match:
        for line in match.group(1).splitlines():
            if ":" in line:
                k, v = line.split(":", 1)
                fm.setdefault(k.strip().lower(), v.strip().strip("\"'"))
        body = raw[match.end():]
    else:
        body = raw
    return fm, body


def strip_markdown_syntax(line: str) -> str:
    cleaned = line.strip().lstrip("-*> ")
    return re.sub(r"[`*]", "", cleaned).strip()


def render_claim_rows(picks: list[str]) -> str:
    rows: list[str] = []
    y_cursor = 184
    for item in picks:
        if y_cursor > 535:
            break
        tag_match = TAG_RE.search(item)
        tag = tag_match.group(1) if tag_match else "KNOWN"
        accent = TAG_COLORS[tag]
        copy_text = TAG_RE.sub("", item).strip(" -:—")
        wrapped = textwrap.wrap(copy_text, width=62, max_lines=2, placeholder="…") or [copy_text[:62]]
        badge = (
            '<rect x="428" y="' + str(y_cursor - 14) + '" width="84" height="20" rx="3" '
            'fill="' + accent + '" fill-opacity="0.16" stroke="' + accent + '" stroke-width="1"/>'
            '<text x="470" y="' + str(y_cursor) + '" text-anchor="middle" fill="' + accent + '" '
            'font-family="SF Mono, Menlo, monospace" font-size="11">[' + tag + ']</text>'
        )
        line_parts: list[str] = []
        for idx, wline in enumerate(wrapped):
            lx = 524 if idx == 0 else 442
            ly = y_cursor + idx * 18
            line_parts.append(
                '<text x="' + str(lx) + '" y="' + str(ly) + '" fill="#E6EDF3" '
                'font-family="SF Mono, Menlo, monospace" font-size="13">' + html.escape(wline) + '</text>'
            )
        rows.append(badge + "".join(line_parts))
        y_cursor += 20 + len(wrapped) * 18
    if rows:
        return "\n".join(rows)
    return '<text x="428" y="184" fill="#8B949E" font-family="SF Mono, Menlo, monospace" font-size="13">(no claims extracted)</text>'


def build_svg(stem: str, rel_doc: str, rel_svg: str, fm: dict[str, str], body: str) -> str:
    clean_body = re.sub(r"```.*?```", "", body, flags=re.DOTALL)
    h1_match = re.search(r"^#\s+(.+)$", clean_body, flags=re.MULTILINE)
    raw_title = fm.get("title") or (h1_match.group(1).strip() if h1_match else stem)
    raw_auth = fm.get("authority") or "Reference"
    raw_status = fm.get("status") or "draft"
    raw_style = fm.get("style") or "aura-visual-doc-v1"

    title = html.escape(raw_title[:46])
    auth = html.escape(raw_auth[:18].upper())
    status = html.escape(raw_status[:14].upper())
    style = html.escape(raw_style[:24])
    status_color = "#B00040" if status == "SUPERSEDED" else "#00FF66"

    h2_headings = [
        html.escape(x.strip()[:28])
        for x in re.findall(r"^##\s+(.+)$", clean_body, flags=re.MULTILINE)
    ][:8]
    if h2_headings:
        h2_svg = "\n".join(
            '<text x="64" y="' + str(302 + i * 28) + '" fill="#E6EDF3" '
            'font-family="SF Mono, Menlo, monospace" font-size="13">- ' + heading + '</text>'
            for i, heading in enumerate(h2_headings)
        )
    else:
        h2_svg = '<text x="64" y="302" fill="#8B949E" font-family="SF Mono, Menlo, monospace" font-size="13">(no ## sections)</text>'

    lines = clean_body.splitlines()
    tagged = [strip_markdown_syntax(ln) for ln in lines if TAG_RE.search(ln)]
    normative = [
        strip_markdown_syntax(ln)
        for ln in lines
        if NORMATIVE_RE.search(ln) and not TAG_RE.search(ln)
    ]
    bullets = [
        strip_markdown_syntax(ln)
        for ln in lines
        if re.match(r"^\s*[-*]\s+\S", ln) and not TAG_RE.search(ln) and not NORMATIVE_RE.search(ln)
    ]
    claims_svg = render_claim_rows((tagged + normative + bullets)[:7])

    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="675" viewBox="0 0 1200 675">\n'
        '<defs><pattern id="aura-grid" width="40" height="40" patternUnits="userSpaceOnUse">'
        '<path d="M 40 0 L 0 0 0 40" fill="none" stroke="#0F141D" stroke-width="1"/></pattern></defs>\n'
        '<rect width="1200" height="675" fill="#05070A"/>\n'
        '<rect x="24" y="24" width="1152" height="627" fill="url(#aura-grid)" stroke="#B00040" stroke-width="2"/>\n'
        '<path d="M 24 38 L 24 24 L 38 24 M 1162 24 L 1176 24 L 1176 38 M 24 637 L 24 651 L 38 651 M 1162 651 L 1176 651 L 1176 637" '
        'fill="none" stroke="#00F0FF" stroke-width="2.5"/>\n'
        '<rect x="24" y="24" width="1152" height="56" fill="#0D1117"/>\n'
        '<text x="44" y="58" fill="#00F0FF" font-family="SF Mono, Menlo, monospace" font-size="17">' + auth + ' // ' + title + '</text>\n'
        '<text x="1156" y="58" text-anchor="end" fill="' + status_color + '" font-family="SF Mono, Menlo, monospace" font-size="15">STATUS: ' + status + '</text>\n'
        '<rect x="44" y="104" width="340" height="468" fill="#0A0E14" fill-opacity="0.94" stroke="#AA00FF" stroke-width="1.5"/>\n'
        '<text x="64" y="136" fill="#AA00FF" font-family="SF Mono, Menlo, monospace" font-size="15">METADATA &amp; OUTLINE</text>\n'
        '<line x1="64" y1="148" x2="364" y2="148" stroke="#1A2230" stroke-width="1"/>\n'
        '<text x="64" y="172" fill="#E6EDF3" font-family="SF Mono, Menlo, monospace" font-size="13">style: ' + style + '</text>\n'
        '<text x="64" y="196" fill="#E6EDF3" font-family="SF Mono, Menlo, monospace" font-size="13">authority: ' + auth + '</text>\n'
        '<text x="64" y="220" fill="#E6EDF3" font-family="SF Mono, Menlo, monospace" font-size="13">doc: ' + html.escape(rel_doc[:28]) + '</text>\n'
        '<line x1="64" y1="238" x2="364" y2="238" stroke="#1A2230" stroke-width="1"/>\n'
        '<text x="64" y="268" fill="#00F0FF" font-family="SF Mono, Menlo, monospace" font-size="14">SECTIONS (##)</text>\n'
        + h2_svg + '\n'
        '<rect x="408" y="104" width="748" height="468" fill="#0A0E14" fill-opacity="0.94" stroke="#00F0FF" stroke-width="1.5"/>\n'
        '<text x="428" y="136" fill="#00F0FF" font-family="SF Mono, Menlo, monospace" font-size="15">EPISTEMIC &amp; NORMATIVE CLAIMS</text>\n'
        '<line x1="428" y1="148" x2="1136" y2="148" stroke="#1A2230" stroke-width="1"/>\n'
        + claims_svg + '\n'
        '<rect x="24" y="595" width="1152" height="56" fill="#0D1117"/>\n'
        '<text x="44" y="629" fill="#00F0FF" font-family="SF Mono, Menlo, monospace" font-size="13">SOURCE: ' + html.escape(rel_svg) + '</text>\n'
        '<text x="600" y="629" text-anchor="middle" fill="#8B949E" font-family="SF Mono, Menlo, monospace" font-size="12">AURA-v1 // 1200x675</text>\n'
        '<text x="1156" y="629" text-anchor="end" fill="#B00040" font-family="SF Mono, Menlo, monospace" font-size="13">ENGINEERED WITH PURPOSE. CRAFTED WITH SOUL.</text>\n'
        '</svg>\n'
    )


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Render symmetric AURA 1200x675 SVGs for governed Wonderland docs."
    )
    parser.add_argument("--docs-root", type=Path, default=DEFAULT_DOCS_ROOT)
    parser.add_argument("--out-dir", type=Path, default=DEFAULT_OUT_DIR)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--dry-run", action="store_true", help="Preview SVG digests without writing files (default)")
    mode.add_argument("--apply", action="store_true", help="Write SVGs and update Markdown front matter")
    args = parser.parse_args()

    try:
        docs_root = resolve_within_workspace(args.docs_root, WORKSPACE_ROOT)
        out_dir = resolve_within_workspace(args.out_dir, WORKSPACE_ROOT)
    except ValueError as exc:
        print(f"ERROR: path escapes workspace root {WORKSPACE_ROOT}: {exc}", file=sys.stderr)
        return 2

    if not docs_root.is_dir():
        print(f"ERROR: docs root not found: {docs_root}", file=sys.stderr)
        return 2

    md_files = sorted(
        p.resolve()
        for p in docs_root.rglob("*.md")
        if p.is_file() and ".git" not in p.parts
    )

    for doc in md_files:
        fm, body = parse_doc(doc)
        rel_doc = doc.relative_to(WORKSPACE_ROOT).as_posix()
        svg_path = out_dir / f"{doc.stem}.svg"
        rel_svg = svg_path.relative_to(WORKSPACE_ROOT).as_posix()

        svg_text = build_svg(doc.stem, rel_doc, rel_svg, fm, body)
        digest = sha256_bytes(svg_text.encode("utf-8"))

        if not args.apply:
            print(f"DRY_RUN {rel_svg} sha256={digest}")
            continue

        out_dir.mkdir(parents=True, exist_ok=True)
        svg_path.write_text(svg_text, encoding="utf-8")

        clean_body = body.lstrip("\n")
        if not TAG_RE.search(clean_body):
            clean_body += f"\n\n- [KNOWN] Bound to canonical AURA SVG visual artifact `{rel_svg}`.\n"

        h1_match = re.search(
            r"^#\s+(.+)$",
            re.sub(r"```.*?```", "", clean_body, flags=re.DOTALL),
            flags=re.MULTILINE,
        )
        title = fm.get("title") or (h1_match.group(1).strip() if h1_match else doc.stem)
        authority = fm.get("authority") or "Reference"
        status = fm.get("status") or "draft"
        style = fm.get("style") or "aura-visual-doc-v1"

        header = (
            f"---\n"
            f"title: {title}\n"
            f"authority: {authority}\n"
            f"status: {status}\n"
            f"style: {style}\n"
            f"source: {rel_svg}\n"
            f"source_sha256: {digest}\n"
            f"---"
        )
        doc.write_text(header + "\n\n" + clean_body, encoding="utf-8")
        print(f"APPLIED {rel_svg} sha256={digest}")

    return 0


if __name__ == "__main__":
    sys.exit(main())
