#!/usr/bin/env zsh
set -euo pipefail

WONDERLAND_ROOT="${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"
ZIP_PATH="${1:-${WONDERLAND_ROOT}/.build/wonderland-59-skills.zip}"
SHA_PATH="${2:-${ZIP_PATH}.sha256}"
DEST_SKILLS_DIR="${3:-${WONDERLAND_ROOT}/skills}"
EXPECTED_COUNT="${EXPECTED_SKILLS_COUNT:-59}"

if [[ ! -f "$ZIP_PATH" ]]; then
  echo "ERROR: Zip archive not found: $ZIP_PATH" >&2
  exit 2
fi

if [[ -f "$SHA_PATH" ]]; then
  ( cd "$(dirname "$ZIP_PATH")" && shasum -a 256 -c "$(basename "$SHA_PATH")" )
fi

TS="$(date +%Y%m%d-%H%M%S)"
if [[ -d "$DEST_SKILLS_DIR" ]]; then
  BK_LOAD="/tmp/wonderland-skills-load-${TS}"
  mkdir -p "$BK_LOAD"
  cp -R "$DEST_SKILLS_DIR" "${BK_LOAD}/skills"
  rm -rf "$DEST_SKILLS_DIR"
fi

mkdir -p "$DEST_SKILLS_DIR"
unzip -q "$ZIP_PATH" -d "$DEST_SKILLS_DIR"

ACTUAL_COUNT="$(find "$DEST_SKILLS_DIR" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')"
echo "Loaded skills into: $DEST_SKILLS_DIR (count=${ACTUAL_COUNT}, expected=${EXPECTED_COUNT})"

if [[ "$ACTUAL_COUNT" -ne "$EXPECTED_COUNT" ]]; then
  echo "ERROR: Skill count mismatch (${ACTUAL_COUNT} != ${EXPECTED_COUNT})" >&2
  exit 1
fi
