#!/usr/bin/env python3
"""Safe Python patcher for triggerPadSafe and processInPlace guards in AuraPlayer."""

from __future__ import annotations

import argparse
import datetime
import re
import shutil
import subprocess
from pathlib import Path

APP_ROOT = Path("/Users/wonderland/Wonderland/apps/aura-player")
SOUNDBOARD_FILE = APP_ROOT / "Sources/Audio/AuraDSPAndSoundboard.swift"
DSP_FILE = APP_ROOT / "Sources/Audio/BinauralCrossfeedDSP.swift"

TRIGGER_BLOCK_PATTERN = re.compile(
    r"public func triggerPadSafe\(_ id: Int, engine: AVAudioEngine\)\s*\{"
    r".*?"
    r"guard padPlayers\.indices\.contains\(id\), let rawBuffer = padBuffers\[id\], rawBuffer\.frameLength > 0 else \{\s*"
    r'logPadDiag\("guard return: missing or empty buffer id=\\\(id\)"\)\s*'
    r"return\s*\n\s*\}",
    re.DOTALL,
)

TRIGGER_GUARD_REPLACEMENT = r"""public func triggerPadSafe(_ id: Int, engine: AVAudioEngine) {
        attachSixteenPadPlayersIfNeeded(to: engine)
        while padPlayers.count < 16 {
            let p = AVAudioPlayerNode()
            padPlayers.append(p)
        }

        guard padPlayers.indices.contains(id),
              padBuffers.indices.contains(id),
              let rawBuffer = padBuffers[id],
              rawBuffer.frameLength > 0 else {
            logPadDiag("guard return: invalid index or missing or empty buffer id=\(id)")
            return
        }"""

PROCESS_IN_PLACE_PATTERN = re.compile(
    r"(func processInPlace\(\s*left:\s*UnsafeMutablePointer<Float>,\s*right:\s*UnsafeMutablePointer<Float>,\s*frameCount:\s*Int\s*\)\s*\{)\s*\n",
    re.MULTILINE,
)

PROCESS_IN_PLACE_GUARD = r"""\1
        guard frameCount > 0 else { return }
"""


def backup_file(path: Path) -> Path:
    stamp = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
    bak = path.with_name(f"{path.name}.{stamp}.bak")
    shutil.copy2(path, bak)
    return bak


def parse_check(path: Path) -> None:
    if shutil.which("swiftc") is None:
        print(f"[INFO] swiftc not found; skipped parse check for {path}")
        return
    res = subprocess.run(
        ["swiftc", "-parse", str(path)],
        capture_output=True,
        text=True,
        check=False,
    )
    if res.returncode == 0:
        print(f"[PASS] swiftc -parse ok: {path}")
    else:
        print(f"[WARN] swiftc -parse issues in {path}:\n{res.stderr.strip()}")


def apply_patch_to_file(
    path: Path,
    pattern: re.Pattern[str],
    replacement: str,
    label: str,
    apply: bool,
) -> None:
    if not path.is_file():
        print(f"[ERROR] Missing file: {path}")
        return
    source = path.read_text(encoding="utf-8")
    updated, count = pattern.subn(replacement, source, count=1)

    if not apply:
        print(f"[DRY-RUN] {label} ({path}): matches={count}")
        return

    bak = backup_file(path)
    print(f"[BACKUP] {bak}")
    if count > 0:
        path.write_text(updated, encoding="utf-8")
        print(f"[PATCHED] {path} ({label})")
    else:
        print(f"[SKIP] No match for {label} in {path}; left untouched")
    parse_check(path)


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Back up and apply triggerPadSafe and processInPlace guards in AuraPlayer."
    )
    parser.add_argument("--apply", action="store_true", help="Write changes with .bak backups")
    args = parser.parse_args()

    apply_patch_to_file(
        SOUNDBOARD_FILE,
        TRIGGER_BLOCK_PATTERN,
        TRIGGER_GUARD_REPLACEMENT,
        "triggerPadSafe bounds & guard",
        args.apply,
    )
    apply_patch_to_file(
        DSP_FILE,
        PROCESS_IN_PLACE_PATTERN,
        PROCESS_IN_PLACE_GUARD,
        "processInPlace frameCount > 0 guard",
        args.apply,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
