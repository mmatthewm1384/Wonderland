#!/usr/bin/env python3
"""Idempotent, backup-safe injector for AudioVaultManager title fallback & v1.5 sidecar check."""

from __future__ import annotations

import argparse
import datetime as dt
import shutil
import subprocess
import sys
from pathlib import Path

MARKER_BEGIN = "// >>> AURA_VAULT_TITLE_FALLBACK_V15_BEGIN"
MARKER_END = "// <<< AURA_VAULT_TITLE_FALLBACK_V15_END"

INJECTED_SWIFT_BLOCK = f"""{MARKER_BEGIN}
extension AudioVaultManager {{
    /// Resolves a display title when index or metadata titles are nil or whitespace.
    static func resolvedTrackTitle(
        indexTitle: String?,
        metadataTitle: String? = nil,
        fileURL: URL
    ) -> String {{
        for candidate in [indexTitle, metadataTitle] {{
            if let trimmed = candidate?.trimmingCharacters(in: .whitespacesAndNewlines),
               !trimmed.isEmpty {{
                return trimmed
            }}
        }}

        let stem = fileURL.deletingPathExtension().lastPathComponent
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return stem.isEmpty ? fileURL.lastPathComponent : stem
    }}

    /// Validates a v1.5.* sidecar adjacent to `audioURL` (or at `sidecarURL`) using `AuraSidecarV15Validator`.
    func validateSidecarV15(
        audioURL: URL,
        sidecarURL: URL? = nil,
        fileManager: FileManager = .default
    ) throws {{
        let resolvedSidecarURL = sidecarURL
            ?? audioURL.deletingPathExtension().appendingPathExtension("json")

        guard fileManager.fileExists(atPath: resolvedSidecarURL.path) else {{
            return
        }}

        guard fileManager.fileExists(atPath: audioURL.path) else {{
            throw AudioVaultError.fileNotFound(audioURL.path)
        }}

        let validator = AuraSidecarV15Validator()
        try validator.validate(audioURL: audioURL, sidecarURL: resolvedSidecarURL)
    }}
}}
{MARKER_END}
"""


def _replace_marked_block(content: str) -> str:
    begin_idx = content.find(MARKER_BEGIN)
    end_idx = content.find(MARKER_END)

    if begin_idx == -1 and end_idx == -1:
        raise RuntimeError(f"Missing start marker {MARKER_BEGIN!r}")
    if begin_idx == -1 or end_idx == -1 or end_idx < begin_idx:
        raise RuntimeError(
            f"Malformed marker pair ({MARKER_BEGIN!r} .. {MARKER_END!r}) in target file"
        )

    end_of_block = end_idx + len(MARKER_END)
    if end_of_block < len(content) and content[end_of_block] == "\n":
        end_of_block += 1

    return content[:begin_idx] + INJECTED_SWIFT_BLOCK + content[end_of_block:]


def _insert_after_anchor(content: str, anchor: str) -> str:
    if not anchor:
        raise RuntimeError("Anchor string must be non-empty")

    matches = content.count(anchor)
    if matches == 0:
        raise RuntimeError(f"Expected anchor not found in target file: {anchor!r}")
    if matches > 1:
        raise RuntimeError(
            f"Expected unique anchor, found {matches} occurrences: {anchor!r}"
        )

    idx = content.index(anchor) + len(anchor)
    prefix = content[:idx]
    suffix = content[idx:]
    sep = "\n\n" if not prefix.endswith("\n\n") else ""
    return f"{prefix}{sep}{INJECTED_SWIFT_BLOCK}{suffix}"


def apply_injection(
    target_path: Path,
    anchor: str,
    dry_run: bool = False,
    parse_check: bool = False,
) -> Path | None:
    if not target_path.is_file():
        raise RuntimeError(f"Target Swift file does not exist: {target_path}")

    original = target_path.read_text(encoding="utf-8")

    has_begin = MARKER_BEGIN in original
    has_end = MARKER_END in original
    if has_begin or has_end:
        updated = _replace_marked_block(original)
    else:
        updated = _insert_after_anchor(original, anchor)

    if updated == original:
        return None

    if dry_run:
        return None

    stamp = dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    backup_path = target_path.with_name(f"{target_path.name}.{stamp}.bak")
    shutil.copy2(target_path, backup_path)

    try:
        target_path.write_text(updated, encoding="utf-8")
        if parse_check:
            subprocess.run(
                ["swiftc", "-parse", str(target_path)],
                check=True,
            )
    except Exception as exc:
        shutil.copy2(backup_path, target_path)
        raise RuntimeError(
            f"Injection failed; restored {target_path} from {backup_path}: {exc}"
        ) from exc

    return backup_path


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Inject or update AudioVaultManager title fallback & v1.5 sidecar helper."
    )
    parser.add_argument(
        "--target",
        type=Path,
        required=True,
        help="Path to AudioVaultManager.swift",
    )
    parser.add_argument(
        "--anchor",
        type=str,
        required=True,
        help="Exact unique anchor string in target Swift file to insert after",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Validate anchor/markers without modifying files",
    )
    parser.add_argument(
        "--swiftc-parse",
        action="store_true",
        help="Run 'swiftc -parse' on target after writing (restores backup on failure)",
    )
    args = parser.parse_args()

    try:
        backup = apply_injection(
            target_path=args.target,
            anchor=args.anchor,
            dry_run=args.dry_run,
            parse_check=args.swiftc_parse,
        )
    except RuntimeError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    if args.dry_run:
        print(f"DRY-RUN OK: {args.target}")
    elif backup is None:
        print(f"UNCHANGED: {args.target}")
    else:
        print(f"UPDATED: {args.target} (backup: {backup})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
