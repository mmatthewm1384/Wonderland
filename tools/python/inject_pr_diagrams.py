#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

DEFAULT_CHAPTER_MAP: dict[str, list[tuple[str, str]]] = {
    "01-baseline-and-voice.md": [
        ("diagram-01-zero-daemon-premise.png", "Chapter 01 — The Zero-Daemon Premise"),
        ("fig-01-mirror-table.svg", "fig 01 mirror table"),
        ("fig-01-claim-lifecycle.svg", "fig 01 claim lifecycle"),
    ],
    "02-node-and-cli.md": [
        ("diagram-02-vfkit-arm64-microvms.png", "Chapter 02 — vfkit and Ephemeral ARM64 Micro-VMs"),
        ("fig-02-worktree-map.svg", "fig 02 worktree map"),
        ("fig-02-wl-dispatch.svg", "fig 02 wl dispatch"),
        ("fig-02-press-gate.svg", "fig 02 press gate"),
    ],
    "03-seed-and-spark.md": [
        ("diagram-03-spsc-arm64-barriers.png", "Chapter 03 — SPSC Rings and ARM64 Barriers"),
        ("wl-sparks.svg", "wl sparks"),
    ],
    "04-crystal-gem-prism.md": [
        ("diagram-04-merkle-dag-and-ttls.png", "Chapter 04 — Merkle-DAG Ledgers, TTLs, and Sovereign Vaults"),
        ("wl-crystals.svg", "wl crystals"),
        ("fig-04-gem-promotion-gate.svg", "fig 04 gem promotion gate"),
        ("fig-04-prism-lifecycle.svg", "fig 04 prism lifecycle"),
    ],
    "05-the-veil.md": [
        ("diagram-05-verification-and-recovery.png", "Chapter 05 — Reproducible Verification and Clean Rollback"),
        ("wl-veil.svg", "wl veil"),
        ("fig-05-veil-containment.svg", "fig 05 veil containment"),
        ("fig-05-secret-hygiene.svg", "fig 05 secret hygiene"),
    ],
    "06-crystal-mesh.md": [
        ("diagram-07-zero-trust-federation-sync.png", "Chapter 06 — Zero-Trust Federation and Offline-First Sync"),
        ("wl-mesh.svg", "wl mesh"),
        ("fig-06-mesh-private-sync.svg", "fig 06 mesh private sync"),
        ("fig-06-mesh-failover.svg", "fig 06 mesh failover"),
    ],
    "07-build-and-release-receipts.md": [
        ("diagram-09-terminal-ergonomics-cleanup-harnesses.png", "Chapter 07 — Terminal Ergonomics and Cleanup Harnesses"),
        ("fig-07-forge-receipt-flow.svg", "fig 07 forge receipt flow"),
    ],
}

IMG_RE = re.compile(r"!\[[^\]]*\]\(\.\./assets/(?:diagrams/)?([^)\s]+)\)")


def resolve_asset_path(asset_name: str, assets_dir: Path) -> str:
    if (assets_dir / "diagrams" / asset_name).exists():
        return f"../assets/diagrams/{asset_name}"
    return f"../assets/{asset_name}"


def load_manifest_files(manifest_path: Path | None) -> set[str]:
    if not manifest_path or not manifest_path.exists():
        return set()
    data = json.loads(manifest_path.read_text(encoding="utf-8"))
    if isinstance(data, dict):
        entries = data.get("diagrams") or data.get("files") or []
        names = set()
        for item in entries:
            if isinstance(item, str):
                names.add(Path(item).name)
            elif isinstance(item, dict) and "file" in item:
                names.add(Path(item["file"]).name)
        return names
    return set()


def inject_chapter(
    chapter_path: Path,
    assets_dir: Path,
    entries: list[tuple[str, str]],
    manifest_names: set[str],
    dry_run: bool,
) -> int:
    original = chapter_path.read_text(encoding="utf-8")
    existing_assets = {Path(m).name for m in IMG_RE.findall(original)}

    to_add: list[str] = []
    for asset_name, alt in entries:
        if asset_name in existing_assets:
            continue
        if asset_name.endswith(".svg") and manifest_names and asset_name not in manifest_names:
            continue
        rel_path = resolve_asset_path(asset_name, assets_dir)
        to_add.append(f"![{alt}]({rel_path})")

    if not to_add:
        return 0

    anchor = "<!-- diagrams:injected -->"
    block = "\n".join(to_add)
    if anchor in original:
        updated = original.replace(anchor, f"{anchor}\n{block}", 1)
    else:
        sep = "" if original.endswith("\n") else "\n"
        updated = f"{original}{sep}\n{block}\n"

    if not dry_run:
        chapter_path.write_text(updated, encoding="utf-8")
    return len(to_add)


def main() -> None:
    parser = argparse.ArgumentParser(description="Idempotent manifest-aware diagram injector for 7-chapter Wonderland build.")
    parser.add_argument("--book-dir", type=Path, required=True)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    chapters_dir = args.book_dir / "chapters"
    assets_dir = args.book_dir / "assets"
    manifest_names = load_manifest_files(assets_dir / "diagrams" / "diagrams-manifest.json")

    total = 0
    for filename, entries in DEFAULT_CHAPTER_MAP.items():
        path = chapters_dir / filename
        if not path.exists():
            print(f"SKIP missing: {path}")
            continue
        added = inject_chapter(path, assets_dir, entries, manifest_names, args.dry_run)
        total += added
        tag = "DRY-RUN" if args.dry_run else "UPDATED"
        print(f"{tag}: {filename} (+{added})")

    print(f"TOTAL_ADDED={total}")


if __name__ == "__main__":
    main()
