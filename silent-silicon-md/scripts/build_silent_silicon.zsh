#!/usr/bin/env zsh
set -euo pipefail

SCRIPT_DIR="${(%):-%x}"
SCRIPT_DIR="${SCRIPT_DIR:A:h}"
TARGET_SCRIPT="${SCRIPT_DIR:h}/build_silent_silicon.zsh"

printf 'DEPRECATED: %s is a wrapper; use %s directly.\n' "$0" "$TARGET_SCRIPT" >&2
[[ -x "$TARGET_SCRIPT" ]] || { echo "ERROR: Missing target script: $TARGET_SCRIPT" >&2; exit 1; }
exec "$TARGET_SCRIPT" "$@"
