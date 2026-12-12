#!/usr/bin/env python3
"""Idempotently inject shared Wonderland path and symlink helpers into Zsh files."""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

BEGIN_MARKER = "# >>> WONDERLAND_SHARED_PATHS >>>"
END_MARKER = "# <<< WONDERLAND_SHARED_PATHS <<<"

WL_SNIPPET = """# >>> WONDERLAND_SHARED_PATHS >>>
wl_shared_root() {
  print -r -- "${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"
}

wl_shared_dirs() {
  local root
  root="$(wl_shared_root)"
  print -r -- \\
    "$root/apps/shared" \\
    "$root/artifacts/adr" \\
    "$root/artifacts/ledger" \\
    "$root/artifacts/staging" \\
    "$root/audio/normalized" \\
    "$root/packages/aura-tokens"
}

wl_shared_links() {
  local root
  root="$(wl_shared_root)"
  print -r -- \\
    "$root/apps/shared/aura.css|$root/packages/aura-tokens/aura.css" \\
    "$root/apps/governance/artifacts|$root/artifacts"
}
# <<< WONDERLAND_SHARED_PATHS <<<"""

SERVE_SNIPPET = """# >>> WONDERLAND_SHARED_PATHS >>>
wl_serve_root() {
  print -r -- "${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"
}

wl_serve_apps_dir() {
  print -r -- "$(wl_serve_root)/apps"
}

wl_serve_shared_css() {
  print -r -- "$(wl_serve_apps_dir)/shared/aura.css"
}

wl_serve_artifacts_dir() {
  print -r -- "$(wl_serve_root)/artifacts"
}
# <<< WONDERLAND_SHARED_PATHS <<<"""


def splice_block(existing: str, block: str) -> tuple[str, str]:
    start_idx = existing.find(BEGIN_MARKER)
    end_idx = existing.find(END_MARKER)

    if start_idx != -1 and end_idx != -1 and end_idx >= start_idx:
        end_line_pos = existing.find("\n", end_idx)
        after = existing[end_line_pos + 1 :] if end_line_pos != -1 else ""
        before = existing[:start_idx]
        updated = f"{before}{block}\n{after}"
        return updated, "replaced"

    if start_idx != -1 or end_idx != -1:
        raise ValueError("Partial WONDERLAND_SHARED_PATHS marker found; inspect file before injecting.")

    sep = "" if not existing or existing.endswith("\n") else "\n"
    updated = f"{existing}{sep}\n{block}\n"
    return updated, "appended"


def process_target(target_path: Path, block: str, apply: bool, check_only: bool) -> int:
    if not target_path.exists():
        print(f"[SKIP] missing target: {target_path}", file=sys.stderr)
        return 1

    original = target_path.read_text(encoding="utf-8")
    updated, action = splice_block(original, block)
    changed = updated != original

    if check_only:
        if changed:
            print(f"[DRIFT] {target_path} would be {action}")
            return 1
        print(f"[OK] {target_path} matches shared path block")
        return 0

    if not apply:
        print(f"[DRY-RUN] {target_path}: {action} (changed={changed})")
        print(block)
        return 0

    if changed:
        target_path.write_text(updated, encoding="utf-8")
    print(f"[APPLIED] {target_path}: {action} (changed={changed})")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Inject Wonderland shared path helpers into Zsh scripts.")
    parser.add_argument(
        "--root",
        type=Path,
        default=Path("/Users/wonderland/Wonderland"),
        help="Wonderland workspace root",
    )
    parser.add_argument("--dry-run", action="store_true", help="Preview changes without writing files")
    parser.add_argument("--check", action="store_true", help="Exit 1 if target files lack or differ from block")
    args = parser.parse_args()

    targets = [
        (args.root / "cli/wl.zsh", WL_SNIPPET),
        (args.root / "cli/serve.zsh", SERVE_SNIPPET),
    ]

    apply = not args.dry_run and not args.check
    rc = 0
    for path, snippet in targets:
        status = process_target(path, snippet, apply=apply, check_only=args.check)
        if status != 0:
            rc = status
    return rc


if __name__ == "__main__":
    raise SystemExit(main())
