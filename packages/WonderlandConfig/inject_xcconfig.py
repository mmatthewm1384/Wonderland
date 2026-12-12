#!/usr/bin/env python3
"""Idempotently inject shared Wonderland Xcode settings into .xcconfig or Info.plist files."""

from __future__ import annotations

import argparse
import plistlib
import sys
from pathlib import Path

BEGIN_XCCONFIG = "// >>> WONDERLAND_SHARED_XCCONFIG >>>"
END_XCCONFIG = "// <<< WONDERLAND_SHARED_XCCONFIG <<<"

XCCONFIG_BLOCK = """// >>> WONDERLAND_SHARED_XCCONFIG >>>
PRODUCT_BUNDLE_PREFIX = com.wonderland
WONDERLAND_APP_GROUP_ID = group.com.wonderland.shared
WONDERLAND_WORKSPACE_ROOT = /Users/wonderland/Wonderland

INFOPLIST_KEY_WonderlandAppGroupID = $(WONDERLAND_APP_GROUP_ID)
INFOPLIST_KEY_WonderlandWorkspaceRoot = $(WONDERLAND_WORKSPACE_ROOT)
// <<< WONDERLAND_SHARED_XCCONFIG <<<"""

PLIST_KEYS: dict[str, str] = {
    "WonderlandAppGroupID": "$(WONDERLAND_APP_GROUP_ID)",
    "WonderlandWorkspaceRoot": "$(WONDERLAND_WORKSPACE_ROOT)",
}


def splice_xcconfig(existing: str, block: str) -> tuple[str, str]:
    start_idx = existing.find(BEGIN_XCCONFIG)
    end_idx = existing.find(END_XCCONFIG)

    if start_idx != -1 and end_idx != -1 and end_idx >= start_idx:
        end_line_pos = existing.find("\n", end_idx)
        after = existing[end_line_pos + 1 :] if end_line_pos != -1 else ""
        before = existing[:start_idx]
        return f"{before}{block}\n{after}", "replaced"

    if start_idx != -1 or end_idx != -1:
        raise ValueError("Partial WONDERLAND_SHARED_XCCONFIG marker found; inspect file before injecting.")

    sep = "" if not existing or existing.endswith("\n") else "\n"
    return f"{existing}{sep}\n{block}\n", "appended"


def update_plist_bytes(raw_bytes: bytes) -> tuple[bytes, str, bool]:
    data = plistlib.loads(raw_bytes)
    if not isinstance(data, dict):
        raise ValueError("Target plist root is not a dictionary.")

    changed = False
    for key, value in PLIST_KEYS.items():
        if data.get(key) != value:
            data[key] = value
            changed = True

    updated = plistlib.dumps(data, sort_keys=False)
    action = "updated" if changed else "unchanged"
    return updated, action, changed


def process_target(target: Path, apply: bool, check_only: bool) -> int:
    if not target.exists():
        print(f"[SKIP] missing file: {target}", file=sys.stderr)
        return 1

    if target.suffix == ".plist":
        raw_before = target.read_bytes()
        updated_bytes, action, changed = update_plist_bytes(raw_before)
        if check_only:
            if changed:
                print(f"[DRIFT] {target} missing or mismatched keys: {list(PLIST_KEYS.keys())}")
                return 1
            print(f"[OK] {target} has required Wonderland Info.plist keys")
            return 0
        if not apply:
            print(f"[DRY-RUN] {target}: {action} (changed={changed})")
            print(updated_bytes.decode("utf-8"))
            return 0
        if changed:
            target.write_bytes(updated_bytes)
        print(f"[APPLIED] {target}: {action} (changed={changed})")
        return 0

    original = target.read_text(encoding="utf-8")
    updated, action = splice_xcconfig(original, XCCONFIG_BLOCK)
    changed = updated != original

    if check_only:
        if changed:
            print(f"[DRIFT] {target} would be {action}")
            return 1
        print(f"[OK] {target} matches shared xcconfig block")
        return 0

    if not apply:
        print(f"[DRY-RUN] {target}: {action} (changed={changed})")
        print(XCCONFIG_BLOCK)
        return 0

    if changed:
        target.write_text(updated, encoding="utf-8")
    print(f"[APPLIED] {target}: {action} (changed={changed})")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Inject shared Wonderland settings into .xcconfig or Info.plist.")
    parser.add_argument(
        "--target",
        type=Path,
        default=Path("/Users/wonderland/Wonderland/packages/WonderlandConfig/WonderlandShared.xcconfig"),
        help="Target .xcconfig or .plist file",
    )
    parser.add_argument("--dry-run", action="store_true", help="Preview changes without modifying files")
    parser.add_argument("--check", action="store_true", help="Exit 1 if file lacks or differs from expected settings")
    args = parser.parse_args()

    apply = not args.dry_run and not args.check
    return process_target(args.target, apply=apply, check_only=args.check)


if __name__ == "__main__":
    raise SystemExit(main())
