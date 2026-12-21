#!/usr/bin/env python3
import argparse
from pathlib import Path

DEFAULT_CHAPTER_IMAGES = {
    "01-baseline-and-voice.md": [
        "![Chapter 01 — The Zero-Daemon Premise](../assets/diagram-01-zero-daemon-premise.png)",
        "![fig 01 mirror table](../assets/diagrams/fig-01-mirror-table.svg)",
        "![fig 01 claim lifecycle](../assets/diagrams/fig-01-claim-lifecycle.svg)",
    ],
    "02-node-and-cli.md": [
        "![Chapter 02 — vfkit and Ephemeral ARM64 Micro-VMs](../assets/diagram-02-vfkit-arm64-microvms.png)",
        "![fig 02 wl dispatch](../assets/diagrams/fig-02-wl-dispatch.svg)",
        "![fig 02 worktree map](../assets/diagrams/fig-02-worktree-map.svg)",
    ],
    "03-seed-and-spark.md": [
        "![Chapter 03 — SPSC Rings and ARM64 Barriers](../assets/diagram-03-spsc-arm64-barriers.png)",
        "![wl sparks](../assets/diagrams/wl-sparks.svg)",
    ],
    "04-crystal-gem-prism.md": [
        "![Chapter 04 — Merkle-DAG Ledgers, TTLs, and Sovereign Vaults](../assets/diagram-04-merkle-dag-and-ttls.png)",
        "![wl crystals](../assets/diagrams/wl-crystals.svg)",
        "![fig 04 gem promotion gate](../assets/diagrams/fig-04-gem-promotion-gate.svg)",
        "![fig 04 prism lifecycle](../assets/diagrams/fig-04-prism-lifecycle.svg)",
    ],
    "05-the-veil.md": [
        "![Chapter 05 — Reproducible Verification and Clean Rollback](../assets/diagram-05-verification-and-recovery.png)",
        "![wl veil](../assets/diagrams/wl-veil.svg)",
        "![fig 05 veil containment](../assets/diagrams/fig-05-veil-containment.svg)",
    ],
    "06-crystal-mesh.md": [
        "![Chapter 06 — Zero-Trust Federation and Offline-First Sync](../assets/diagram-07-zero-trust-federation-sync.png)",
        "![wl mesh](../assets/diagrams/wl-mesh.svg)",
        "![fig 06 mesh private sync](../assets/diagrams/fig-06-mesh-private-sync.svg)",
        "![fig 06 mesh failover](../assets/diagrams/fig-06-mesh-failover.svg)",
    ],
    "07-build-and-release-receipts.md": [
        "![Chapter 07 — Terminal Ergonomics and Cleanup Harnesses](../assets/diagram-09-terminal-ergonomics-cleanup-harnesses.png)",
        "![fig 07 forge receipt flow](../assets/diagrams/fig-07-forge-receipt-flow.svg)",
    ],
}


def inject_chapter(path: Path, lines_to_add: list[str], dry_run: bool) -> int:
    original = path.read_text(encoding="utf-8")
    missing = [line for line in lines_to_add if line not in original]
    if not missing:
        return 0

    anchor = "<!-- diagrams:injected -->"
    if anchor in original:
        updated = original.replace(anchor, anchor + "\n" + "\n".join(missing), 1)
    else:
        sep = "" if original.endswith("\n") else "\n"
        updated = original + sep + "\n" + "\n".join(missing) + "\n"

    if not dry_run:
        path.write_text(updated, encoding="utf-8")
    return len(missing)


def main() -> None:
    parser = argparse.ArgumentParser(description="Idempotently inject diagram links into 7-chapter book.")
    parser.add_argument("--chapters-dir", type=Path, required=True)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    total_added = 0
    for filename, refs in DEFAULT_CHAPTER_IMAGES.items():
        target = args.chapters_dir / filename
        if not target.exists():
            print(f"SKIP missing: {target}")
            continue
        added = inject_chapter(target, refs, args.dry_run)
        total_added += added
        mode = "DRY-RUN" if args.dry_run else "UPDATED"
        print(f"{mode}: {filename} (+{added} refs)")

    print(f"TOTAL_ADDED={total_added}")


if __name__ == "__main__":
    main()
