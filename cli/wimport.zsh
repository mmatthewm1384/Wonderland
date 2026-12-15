#!/usr/bin/env zsh
set -euo pipefail

WONDERLAND_ROOT="${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"
IMPORT_SCRIPT="$WONDERLAND_ROOT/scripts/import_from_drive.py"

wl-drive-import() {
  local source_path="Inbox"
  local dry_run_flag=""

  while (( $# > 0 )); do
    case "$1" in
      --source)
        shift
        source_path="${1:?Missing value for --source}"
        ;;
      --dry-run)
        dry_run_flag="--dry-run"
        ;;
      *)
        print -u2 -- "[wl-drive-import] Unknown argument: $1"
        return 2
        ;;
    esac
    shift
  done

  if [[ ! -f "$IMPORT_SCRIPT" ]]; then
    print -u2 -- "[wl-drive-import] Missing script: $IMPORT_SCRIPT"
    return 1
  fi

  python3 "$IMPORT_SCRIPT" --source "$source_path" ${dry_run_flag:+$dry_run_flag}
}
