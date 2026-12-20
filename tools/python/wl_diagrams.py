#!/usr/bin/env python3
"""Deterministic SVG diagram synthesizer for Wonderland 7-chapter build.

Generates 1200x675 AURA dark-surface SVGs with #B00040 focal accents for:
  - wl-crystals.svg  (Ch. 4: Crystal persistent storage & PRISM/Gem boundary)
  - wl-sparks.svg    (Ch. 3: Ephemeral Spark micro-VMs on golden-debian-trixie-0.1.4.img)
  - wl-veil.svg      (Ch. 5: Veil isolation boundary & parent Seed protection)
  - wl-mesh.svg      (Ch. 6: Crystal Mesh private sync & UNKNOWN multi-node status)

Also emits MANIFEST.sha256 (sorted, deterministic) and supports --check.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable

WIDTH = 1200
HEIGHT = 675

BG_SURFACE = "#0B0D12"
PANEL_SURFACE = "#131722"
PANEL_BORDER = "#2A3142"
TEXT_PRIMARY = "#F3F5F8"
TEXT_MUTED = "#9AA4B8"
ACCENT_CRIMSON = "#B00040"
ACCENT_SOFT = "#3A0A1D"
STATUS_KNOWN = "#2E8B57"
STATUS_UNKNOWN = "#B07D00"
STATUS_PROPOSED = "#4A6FA5"

SEED_BASELINE = "golden-debian-trixie-0.1.4.img"
SEED_SHA256_PREFIX = "1a77f249432aecda"


@dataclass(frozen=True)
class DiagramSpec:
    slug: str
    chapter: str
    title: str
    subtitle: str
    status_tag: str
    status_color: str
    nodes: tuple[tuple[str, str, str], ...]  # (label, detail, accent_border)
    edges: tuple[tuple[int, int, str], ...]    # (from_idx, to_idx, label)
    footer_note: str


DIAGRAMS: tuple[DiagramSpec, ...] = (
    DiagramSpec(
        slug="wl-crystals",
        chapter="CH. 04",
        title="CRYSTALS & PRISM ARTIFACTS",
        subtitle="Persistent memory archives, Gem promotion, and on-demand verification",
        status_tag="KNOWN",
        status_color=STATUS_KNOWN,
        nodes=(
            ("Crystal Store", "tar.zstd + SHA-256", PANEL_BORDER),
            ("Gem Index", "Curated metadata", PANEL_BORDER),
            ("PRISM Receipt", "Lifecycle attestation", ACCENT_CRIMSON),
        ),
        edges=(
            (0, 1, "index"),
            (1, 2, "promote"),
        ),
        footer_note="Zero-daemon recall: shasum -a 256 -c + tar --zstd extract",
    ),
    DiagramSpec(
        slug="wl-sparks",
        chapter="CH. 03",
        title="SPARK MICRO-VM LIFECYCLE",
        subtitle=f"Ephemeral vfkit guests from {SEED_BASELINE} ({SEED_SHA256_PREFIX}...)",
        status_tag="PARTIAL / UNKNOWN SOCKET",
        status_color=STATUS_UNKNOWN,
        nodes=(
            ("Immutable Seed", SEED_BASELINE, PANEL_BORDER),
            ("Spark Guest", "vfkit + virtio-fs", ACCENT_CRIMSON),
            ("vsock Probe", "vsock-agent.sock [UNKNOWN]", STATUS_UNKNOWN),
        ),
        edges=(
            (0, 1, "CoW clone"),
            (1, 2, "pending sock"),
        ),
        footer_note="Guest-side virtio_vsock_active_rtt & nerdctl_probe_ms remain UNKNOWN",
    ),
    DiagramSpec(
        slug="wl-veil",
        chapter="CH. 05",
        title="VEIL ISOLATION BOUNDARY",
        subtitle="Containment & recovery without mutating parent Seed or host main",
        status_tag="KNOWN",
        status_color=STATUS_KNOWN,
        nodes=(
            ("Parent Seed", "Read-only baseline", PANEL_BORDER),
            ("Veil Fence", "No secret bleed / trap teardown", ACCENT_CRIMSON),
            ("Scratch Spark", "Disposable worktree", PANEL_BORDER),
        ),
        edges=(
            (0, 2, "isolated"),
            (2, 1, "containment"),
        ),
        footer_note="main pinned at silent-silicon-v1.0.0-r2; worktrees stay isolated",
    ),
    DiagramSpec(
        slug="wl-mesh",
        chapter="CH. 06",
        title="CRYSTAL MESH TOPOLOGY",
        subtitle="Private sync boundaries with public relays disabled",
        status_tag="PROPOSED / UNKNOWN",
        status_color=STATUS_PROPOSED,
        nodes=(
            ("Node A (M4)", "Local Crystal + wl", ACCENT_CRIMSON),
            ("Private Link", "No global discovery", PANEL_BORDER),
            ("Node B (Peer)", "Multi-node RTT [UNKNOWN]", STATUS_UNKNOWN),
        ),
        edges=(
            (0, 1, "direct"),
            (1, 2, "unverified"),
        ),
        footer_note="Multi-node Spark sync stays marked UNKNOWN until live probe captured",
    ),
)


def _xml_escape(value: str) -> str:
    return (
        value.replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace('"', "&quot;")
    )


def render_svg(spec: DiagramSpec) -> str:
    box_w = 310
    box_h = 155
    box_y = 250
    xs = (110, 445, 780)

    parts: list[str] = [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {WIDTH} {HEIGHT}" '
        f'width="{WIDTH}" height="{HEIGHT}" role="img" '
        f'aria-label="{_xml_escape(spec.title)}">',
        "  <defs>",
        '    <pattern id="aura-grid" width="40" height="40" patternUnits="userSpaceOnUse">',
        f'      <path d="M 40 0 L 0 0 0 40" fill="none" stroke="#1B2130" stroke-width="1"/>',
        "    </pattern>",
        '    <marker id="arrow-crimson" viewBox="0 0 10 10" refX="9" refY="5" '
        'markerWidth="8" markerHeight="8" orient="auto-start-reverse">',
        f'      <path d="M 0 1 L 10 5 L 0 9 z" fill="{ACCENT_CRIMSON}"/>',
        "    </marker>",
        "  </defs>",
        f'  <rect width="{WIDTH}" height="{HEIGHT}" fill="{BG_SURFACE}"/>',
        f'  <rect width="{WIDTH}" height="{HEIGHT}" fill="url(#aura-grid)" opacity="0.65"/>',
        f'  <rect x="36" y="36" width="{WIDTH - 72}" height="{HEIGHT - 72}" rx="14" '
        f'fill="none" stroke="{PANEL_BORDER}" stroke-width="1.5"/>',
        f'  <rect x="36" y="36" width="10" height="{HEIGHT - 72}" rx="4" fill="{ACCENT_CRIMSON}"/>',
        # Header
        f'  <rect x="76" y="72" width="110" height="32" rx="6" '
        f'fill="{ACCENT_SOFT}" stroke="{ACCENT_CRIMSON}" stroke-width="1.2"/>',
        f'  <text x="131" y="94" fill="{TEXT_PRIMARY}" font-family="ui-monospace, SFMono-Regular, Menlo, monospace" '
        f'font-size="14" font-weight="700" text-anchor="middle">{_xml_escape(spec.chapter)}</text>',
        f'  <rect x="202" y="72" width="250" height="32" rx="6" '
        f'fill="{PANEL_SURFACE}" stroke="{spec.status_color}" stroke-width="1.2"/>',
        f'  <text x="327" y="94" fill="{TEXT_PRIMARY}" font-family="ui-monospace, SFMono-Regular, Menlo, monospace" '
        f'font-size="13" font-weight="600" text-anchor="middle">{_xml_escape(spec.status_tag)}</text>',
        f'  <text x="76" y="152" fill="{TEXT_PRIMARY}" font-family="system-ui, -apple-system, sans-serif" '
        f'font-size="34" font-weight="700" letter-spacing="0.5">{_xml_escape(spec.title)}</text>',
        f'  <text x="76" y="190" fill="{TEXT_MUTED}" font-family="system-ui, -apple-system, sans-serif" '
        f'font-size="18">{_xml_escape(spec.subtitle)}</text>',
    ]

    # Edges
    for src_idx, dst_idx, label in spec.edges:
        x1 = xs[src_idx] + box_w
        x2 = xs[dst_idx]
        y = box_y + box_h // 2
        mid_x = (x1 + x2) / 2
        parts.append(
            f'  <line x1="{x1 + 6}" y1="{y}" x2="{x2 - 8}" y2="{y}" '
            f'stroke="{ACCENT_CRIMSON}" stroke-width="2.5" marker-end="url(#arrow-crimson)"/>'
        )
        parts.append(
            f'  <text x="{mid_x}" y="{y - 14}" fill="{TEXT_MUTED}" '
            f'font-family="ui-monospace, SFMono-Regular, Menlo, monospace" '
            f'font-size="13" text-anchor="middle">{_xml_escape(label)}</text>'
        )

    # Nodes
    for idx, (label, detail, border_color) in enumerate(spec.nodes):
        x = xs[idx]
        stroke_w = "2.5" if border_color == ACCENT_CRIMSON else "1.5"
        parts.extend(
            [
                f'  <rect x="{x}" y="{box_y}" width="{box_w}" height="{box_h}" rx="12" '
                f'fill="{PANEL_SURFACE}" stroke="{border_color}" stroke-width="{stroke_w}"/>',
                f'  <rect x="{x}" y="{box_y}" width="{box_w}" height="8" rx="4" fill="{ACCENT_CRIMSON}"/>',
                f'  <text x="{x + 22}" y="{box_y + 56}" fill="{TEXT_PRIMARY}" '
                f'font-family="system-ui, -apple-system, sans-serif" font-size="22" font-weight="700">'
                f"{_xml_escape(label)}</text>",
                f'  <text x="{x + 22}" y="{box_y + 102}" fill="{TEXT_MUTED}" '
                f'font-family="ui-monospace, SFMono-Regular, Menlo, monospace" font-size="14">'
                f"{_xml_escape(detail)}</text>",
            ]
        )

    # Footer
    parts.extend(
        [
            f'  <line x1="76" y1="{HEIGHT - 110}" x2="{WIDTH - 76}" y2="{HEIGHT - 110}" '
            f'stroke="{PANEL_BORDER}" stroke-width="1"/>',
            f'  <text x="76" y="{HEIGHT - 72}" fill="{TEXT_MUTED}" '
            f'font-family="ui-monospace, SFMono-Regular, Menlo, monospace" font-size="15">'
            f"{_xml_escape(spec.footer_note)}</text>",
            f'  <text x="{WIDTH - 76}" y="{HEIGHT - 72}" fill="{ACCENT_CRIMSON}" '
            f'font-family="ui-monospace, SFMono-Regular, Menlo, monospace" font-size="14" '
            f'text-anchor="end">AURA #B00040</text>',
            "</svg>",
        ]
    )
    return "\n".join(parts) + "\n"


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def synthesize(out_dir: Path, check_only: bool = False) -> int:
    out_dir.mkdir(parents=True, exist_ok=True)
    manifest_lines: list[str] = []
    entries: list[dict[str, str]] = []
    mismatches = 0

    for spec in sorted(DIAGRAMS, key=lambda d: d.slug):
        svg_path = out_dir / f"{spec.slug}.svg"
        payload = render_svg(spec).encode("utf-8")
        digest = sha256_bytes(payload)

        if check_only:
            if not svg_path.exists():
                print(f"MISSING: {svg_path}", file=sys.stderr)
                mismatches += 1
            else:
                actual = sha256_bytes(svg_path.read_bytes())
                if actual != digest:
                    print(f"DRIFT:   {svg_path} expected={digest[:12]} actual={actual[:12]}", file=sys.stderr)
                    mismatches += 1
                else:
                    print(f"OK:      {svg_path.name}  {digest}")
        else:
            svg_path.write_bytes(payload)
            print(f"WROTE:   {svg_path}  {digest}")

        manifest_lines.append(f"{digest}  {svg_path.name}")
        entries.append(
            {
                "file": svg_path.name,
                "chapter": spec.chapter,
                "status": spec.status_tag,
                "sha256": digest,
            }
        )

    manifest_path = out_dir / "MANIFEST.sha256"
    manifest_bytes = ("\n".join(manifest_lines) + "\n").encode("utf-8")
    index_path = out_dir / "diagrams-manifest.json"
    index_bytes = (json.dumps({"diagrams": entries}, indent=2) + "\n").encode("utf-8")

    if check_only:
        if not manifest_path.exists() or manifest_path.read_bytes() != manifest_bytes:
            print(f"DRIFT:   {manifest_path}", file=sys.stderr)
            mismatches += 1
        return 1 if mismatches else 0

    manifest_path.write_bytes(manifest_bytes)
    index_path.write_bytes(index_bytes)
    print(f"WROTE:   {manifest_path}")
    print(f"WROTE:   {index_path}")
    return 0


def parse_args(argv: Iterable[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Synthesize Wonderland AURA SVG diagrams.")
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path("/private/tmp/wonderland-7ch-rebuild/book-wonderland-7ch/assets/diagrams"),
        help="Output directory for SVG diagrams and MANIFEST.sha256",
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="Verify existing SVGs and MANIFEST.sha256 without writing",
    )
    return parser.parse_args(list(argv))


def main(argv: Iterable[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)
    return synthesize(args.out_dir, check_only=args.check)


if __name__ == "__main__":
    raise SystemExit(main())
