#!/usr/bin/env python3
"""Emit deterministic AURA SVG diagrams for the remaining 18 book-wonderland-7ch slots."""

from __future__ import annotations

import argparse
import hashlib
import html
from pathlib import Path

AURA_BG = "#05070A"
AURA_PANEL = "#05070A"
AURA_CRIMSON = "#B00040"
AURA_CYAN = "#00F0FF"
AURA_VIOLET = "#AA00FF"
AURA_EMERALD = "#00FF66"
AURA_TEXT = "#F5F0E6"
AURA_MUTED = "#B00040"

EXISTING_MANIFEST_FILES = {
    "wl-crystals.svg",
    "wl-mesh.svg",
    "wl-sparks.svg",
    "wl-veil.svg",
}

REMAINING_DIAGRAMS: list[tuple[str, str, str, str]] = [
    ("fig-00-aura-tokens.svg", "FRONT MATTER", "AURA Tokens & Epistemic Key", AURA_CRIMSON),
    ("fig-01-mirror-table.svg", "CH. 01", "Metaphor to Primitive Map", AURA_CYAN),
    ("fig-01-claim-lifecycle.svg", "CH. 01", "Claim Lifecycle Gates", AURA_VIOLET),
    ("fig-02-worktree-map.svg", "CH. 02", "Worktree & Baseline Isolation", AURA_EMERALD),
    ("fig-02-wl-dispatch.svg", "CH. 02", "wl() Dispatch Precedence", AURA_CYAN),
    ("fig-02-press-gate.svg", "CH. 02", "151-199p Press Gate Flow", AURA_CRIMSON),
    ("fig-03-seed-digest-chain.svg", "CH. 03", "Seed 0.1.4 Digest Chain", AURA_EMERALD),
    ("fig-03-spark-teardown.svg", "CH. 03", "Spark Teardown Hygiene", AURA_CYAN),
    ("fig-03-vsock-probe-gap.svg", "CH. 03", "vsock Probe Gap (UNKNOWN)", AURA_CRIMSON),
    ("fig-03-guest-rtt-matrix.svg", "CH. 03", "Host vs Guest RTT Matrix", AURA_VIOLET),
    ("fig-04-gem-promotion-gate.svg", "CH. 04", "Gem Promotion Gate", AURA_EMERALD),
    ("fig-04-prism-lifecycle.svg", "CH. 04", "PRISM Completion Prompt", AURA_CYAN),
    ("fig-05-veil-containment.svg", "CH. 05", "Veil Seed Containment", AURA_CRIMSON),
    ("fig-05-secret-hygiene.svg", "CH. 05", "Secret Redaction Boundary", AURA_VIOLET),
    ("fig-06-mesh-private-sync.svg", "CH. 06", "Private Mesh Topology", AURA_CYAN),
    ("fig-06-mesh-failover.svg", "CH. 06", "Partition & Sync Ordering", AURA_VIOLET),
    ("fig-07-forge-receipt-flow.svg", "CH. 07", "SHA256SUMS & Receipt Flow", AURA_EMERALD),
    ("fig-99-release-ledger.svg", "APPENDIX", "Release Checklist Ledger", AURA_CRIMSON),
]


def render_svg(filename: str, section: str, title: str, accent: str) -> str:
    stem = html.escape(filename.removesuffix(".svg"))
    sec_esc = html.escape(section)
    title_esc = html.escape(title)
    accent_esc = html.escape(accent)
    node_hash = hashlib.sha256(filename.encode("utf-8")).hexdigest()[:12]

    return (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 675" '
        'width="1200" height="675" role="img" '
        f'aria-label="{sec_esc}: {title_esc}">\n'
        f'  <rect width="1200" height="675" fill="{AURA_BG}"/>\n'
        f'  <rect x="36" y="36" width="1128" height="603" rx="12" '
        f'fill="{AURA_PANEL}" stroke="{accent_esc}" stroke-width="2"/>\n'
        f'  <rect x="36" y="36" width="1128" height="8" rx="4" fill="{accent_esc}"/>\n'
        f'  <text x="76" y="102" fill="{AURA_CYAN}" font-family="ui-monospace,Menlo,monospace" '
        f'font-size="20" letter-spacing="2">{sec_esc}</text>\n'
        f'  <text x="76" y="156" fill="{AURA_TEXT}" font-family="ui-sans-serif,system-ui,sans-serif" '
        f'font-size="40" font-weight="700">{title_esc}</text>\n'
        f'  <line x1="76" y1="192" x2="1124" y2="192" stroke="{AURA_CRIMSON}" stroke-width="1.5"/>\n'
        f'  <rect x="76" y="236" width="320" height="260" rx="8" fill="{AURA_BG}" '
        f'stroke="{AURA_CYAN}" stroke-width="1.5"/>\n'
        f'  <rect x="440" y="236" width="320" height="260" rx="8" fill="{AURA_BG}" '
        f'stroke="{accent_esc}" stroke-width="1.5"/>\n'
        f'  <rect x="804" y="236" width="320" height="260" rx="8" fill="{AURA_BG}" '
        f'stroke="{AURA_EMERALD}" stroke-width="1.5"/>\n'
        f'  <text x="104" y="282" fill="{AURA_CYAN}" font-family="ui-monospace,Menlo,monospace" '
        f'font-size="18">INPUT / INVARIANT</text>\n'
        f'  <text x="468" y="282" fill="{accent_esc}" font-family="ui-monospace,Menlo,monospace" '
        f'font-size="18">GATE / BOUNDARY</text>\n'
        f'  <text x="832" y="282" fill="{AURA_EMERALD}" font-family="ui-monospace,Menlo,monospace" '
        f'font-size="18">RECEIPT / STATE</text>\n'
        f'  <line x1="396" y1="366" x2="440" y2="366" stroke="{AURA_TEXT}" stroke-width="2.5"/>\n'
        f'  <line x1="760" y1="366" x2="804" y2="366" stroke="{AURA_TEXT}" stroke-width="2.5"/>\n'
        f'  <text x="76" y="586" fill="{AURA_MUTED}" font-family="ui-monospace,Menlo,monospace" '
        f'font-size="18">id={stem}  seed={node_hash}  palette=AURA-P3</text>\n'
        "</svg>\n"
    )


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate deterministic AURA SVG diagrams.")
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path("/private/tmp/wonderland-7ch-rebuild/book-wonderland-7ch/assets/diagrams"),
    )
    parser.add_argument("--append-manifest", action="store_true")
    args = parser.parse_args()

    out_dir = args.out_dir
    out_dir.mkdir(parents=True, exist_ok=True)
    manifest_path = out_dir / "MANIFEST.sha256"

    existing_lines: set[str] = set()
    if manifest_path.exists():
        for line in manifest_path.read_text(encoding="utf-8").splitlines():
            parts = line.strip().split()
            if len(parts) >= 2:
                existing_lines.add(parts[-1])

    appended: list[str] = []
    written = 0
    for filename, section, title, accent in REMAINING_DIAGRAMS:
        if filename in EXISTING_MANIFEST_FILES:
            continue
        target = out_dir / filename
        svg_bytes = render_svg(filename, section, title, accent).encode("utf-8")
        target.write_bytes(svg_bytes)
        digest = hashlib.sha256(svg_bytes).hexdigest()
        written += 1
        if args.append_manifest and filename not in existing_lines:
            appended.append(f"{digest}  {filename}")

    if args.append_manifest and appended:
        prefix = ""
        if manifest_path.exists() and not manifest_path.read_text(encoding="utf-8").endswith("\n"):
            prefix = "\n"
        with manifest_path.open("a", encoding="utf-8") as fh:
            fh.write(prefix + "\n".join(appended) + "\n")

    skipped = len(REMAINING_DIAGRAMS) - written
    print(f"Generated {written} deterministic SVGs in {out_dir} (skipped={skipped})")
    if args.append_manifest:
        print(f"Appended {len(appended)} entries to {manifest_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
