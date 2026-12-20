#!/usr/bin/env python3
"""Idempotently inject, check, or update aura_sim_deploy in a Zsh script."""

from __future__ import annotations

import argparse
import datetime as dt
import difflib
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

START_MARKER = "# >>> aura_sim_deploy (managed)"
END_MARKER = "# <<< aura_sim_deploy (managed)"

FUNCTION_BLOCK = f"""{START_MARKER}
aura_sim_deploy() {{
  local udid="${{AURA_SIM_UDID:-B36E5F97-89B7-4D2A-A11A-865E38E2D965}}"
  local proj="/Users/wonderland/Wonderland/apps/aura-player/AuraPlayer.xcodeproj"
  local scheme="AuraPlayer"
  local bundle_id="com.wonderland.AuraPlayer"
  local dd="/tmp/AuraPlayerSimDerivedData"
  local stream_logs=0
  local shutdown_after=0
  local log_window="30s"
  local predicate=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -l|--logs) stream_logs=1; shift ;;
      -s|--shutdown) shutdown_after=1; shift ;;
      --log-window) log_window="${{2:?missing value for --log-window}}"; shift 2 ;;
      --predicate) predicate="${{2:?missing value for --predicate}}"; shift 2 ;;
      --udid) udid="${{2:?missing value for --udid}}"; shift 2 ;;
      -h|--help)
        print -u2 "usage: aura_sim_deploy [-l|--logs] [-s|--shutdown] [--log-window 30s] [--predicate EXPR] [--udid UDID]"
        return 0
        ;;
      *)
        print -u2 "aura_sim_deploy: unknown option: $1"
        return 2
        ;;
    esac
  done

  [[ -n "$predicate" ]] || predicate="subsystem == \\"$bundle_id\\""

  cleanup_aura_sim_deploy() {{
    local rc=$?
    rm -rf "$dd"
    if (( shutdown_after )); then
      xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true
    fi
    return "$rc"
  }}
  trap cleanup_aura_sim_deploy EXIT INT TERM

  local sim_state
  sim_state="$(xcrun simctl list devices available 2>/dev/null | awk -v id="$udid" '$0 ~ id {{ if ($0 ~ /\\(Booted\\)/) print "Booted"; else if ($0 ~ /\\(Shutdown\\)/) print "Shutdown"; }}')"
  if [[ "$sim_state" == "Shutdown" ]]; then
    xcrun simctl boot "$udid" || return $?
    xcrun simctl bootstatus "$udid" -b >/dev/null 2>&1 || true
  elif [[ -z "$sim_state" ]]; then
    print -u2 "aura_sim_deploy: simulator UDID not found in available devices: $udid"
    return 1
  fi

  xcodebuild -project "$proj" \\
    -scheme "$scheme" \\
    -configuration Debug \\
    -destination "platform=iOS Simulator,id=$udid" \\
    -derivedDataPath "$dd" \\
    CODE_SIGNING_ALLOWED=NO \\
    build || return $?

  xcrun simctl install "$udid" "$dd/Build/Products/Debug-iphonesimulator/AuraPlayer.app" || return $?
  xcrun simctl launch "$udid" "$bundle_id" || return $?

  if (( stream_logs )); then
    xcrun simctl spawn "$udid" log stream \\
      --level debug \\
      --predicate "$predicate" \\
      --style compact
  elif (( shutdown_after )); then
    sleep 2
    xcrun simctl spawn "$udid" log show \\
      --last "$log_window" \\
      --info \\
      --debug \\
      --predicate "$predicate" \\
      --style compact || true
  fi

  trap - EXIT INT TERM
  cleanup_aura_sim_deploy
}}
{END_MARKER}
"""


def splice_block(original: str, block: str) -> str:
    start_idx = original.find(START_MARKER)
    end_idx = original.find(END_MARKER)

    if (start_idx == -1) != (end_idx == -1):
        raise ValueError("Found only one aura_sim_deploy sentinel marker; repair manually.")

    if start_idx != -1 and end_idx != -1:
        end_after = end_idx + len(END_MARKER)
        if original[end_after : end_after + 1] == "\n":
            end_after += 1
        return original[:start_idx] + block + original[end_after:]

    sep = "" if not original or original.endswith("\n\n") else ("\n" if original.endswith("\n") else "\n\n")
    return original + sep + block


def validate_zsh_syntax(content: str) -> None:
    zsh_bin = shutil.which("zsh")
    if not zsh_bin:
        return
    with tempfile.NamedTemporaryFile("w", suffix=".zsh", delete=True) as tmp:
        tmp.write(content)
        tmp.flush()
        proc = subprocess.run([zsh_bin, "-n", tmp.name], capture_output=True, text=True)
        if proc.returncode != 0:
            raise RuntimeError(f"zsh -n failed:\n{proc.stderr.strip()}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Inject aura_sim_deploy into a Zsh file.")
    parser.add_argument(
        "--target",
        type=Path,
        default=Path("/Users/wonderland/Wonderland/cli/wl.zsh"),
        help="Target Zsh file path",
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="Exit non-zero if target is out of sync without modifying files",
    )
    parser.add_argument("--apply", action="store_true", help="Write changes (default is dry-run)")
    parser.add_argument("--no-backup", action="store_true", help="Skip creating a timestamped .bak file")
    args = parser.parse_args()

    if args.check and args.apply:
        print("Cannot combine --check and --apply.", file=sys.stderr)
        return 2

    target = args.target
    original = target.read_text(encoding="utf-8") if target.exists() else ""
    updated = splice_block(original, FUNCTION_BLOCK)

    validate_zsh_syntax(updated)

    diff = "".join(
        difflib.unified_diff(
            original.splitlines(keepends=True),
            updated.splitlines(keepends=True),
            fromfile=f"a/{target.name}",
            tofile=f"b/{target.name}",
        )
    )

    if original == updated:
        print(f"In sync: {target}")
        return 0

    if args.check:
        print(diff)
        print(f"Out of sync: {target}", file=sys.stderr)
        return 1

    if not args.apply:
        print(diff)
        print("Dry-run only. Re-run with --apply to write.")
        return 0

    target.parent.mkdir(parents=True, exist_ok=True)
    if target.exists() and not args.no_backup:
        stamp = dt.datetime.now().strftime("%Y%m%d-%H%M%S")
        backup = target.with_name(f"{target.name}.{stamp}.bak")
        shutil.copy2(target, backup)
        print(f"Backup written: {backup}")

    target.write_text(updated, encoding="utf-8")
    print(f"Updated: {target}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
