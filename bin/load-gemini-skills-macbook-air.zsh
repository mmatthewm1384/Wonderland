#!/usr/bin/env zsh
set -euo pipefail

WONDERLAND_ROOT="${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"
ZIP_PATH="${1:-/Users/wonderland/Downloads/gemini-59-skills.zip}"
SHA_PATH="${2:-${WONDERLAND_ROOT}/.build/gemini-59-skills.zip.sha256}"
TARGET_SKILLS_DIR="${3:-${WONDERLAND_ROOT}/skills}"
EXPECTED_SKILL_DIRS="${EXPECTED_SKILL_DIRS:-59}"

if [[ ! -f "$ZIP_PATH" ]]; then
  echo "ERROR: Archive not found: $ZIP_PATH" >&2
  exit 2
fi

if [[ -f "$SHA_PATH" ]]; then
  ( cd "$(dirname "$SHA_PATH")" && shasum -a 256 -c "$(basename "$SHA_PATH")" )
fi

TS="$(date +%Y%m%d-%H%M%S)"
if [[ -d "$TARGET_SKILLS_DIR" ]]; then
  BK_LOAD="/tmp/wonderland-skills-load-${TS}"
  mkdir -p "$BK_LOAD"
  cp -R "$TARGET_SKILLS_DIR" "${BK_LOAD}/skills"
  rm -rf "$TARGET_SKILLS_DIR"
fi

mkdir -p "$TARGET_SKILLS_DIR"
unzip -q "$ZIP_PATH" -d "$TARGET_SKILLS_DIR"

ACTUAL_DIRS="$(find "$TARGET_SKILLS_DIR" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')"
echo "Overwritten: $TARGET_SKILLS_DIR (skill_dirs=${ACTUAL_DIRS}, expected=${EXPECTED_SKILL_DIRS})"
test -f "${TARGET_SKILLS_DIR}/manifest.json"
[[ "$ACTUAL_DIRS" -eq "$EXPECTED_SKILL_DIRS" ]]
