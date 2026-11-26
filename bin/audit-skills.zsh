#!/usr/bin/env zsh
set -euo pipefail

WORKSPACE_ROOT="${WONDERLAND_ROOT:-/Users/Wonderland/wonderland}"
SKILLS_DIR="${WORKSPACE_ROOT}/skills"
AUDITOR="${WORKSPACE_ROOT}/scripts/audit_skills.py"
DIST_DIR="${WORKSPACE_ROOT}/.build/skills-dist"

if [[ ! -f "$AUDITOR" ]]; then
  echo "ERROR: Auditor script not found at $AUDITOR" >&2
  exit 2
fi

if [[ "${1:-}" == "--build-zips" ]]; then
  python3 "$AUDITOR" --skills-dir "$SKILLS_DIR" --expected-count 50 --build-zips --dist-dir "$DIST_DIR"
  ( cd "$DIST_DIR" && shasum -a 256 -c SHA256SUMS.txt )
else
  python3 "$AUDITOR" --skills-dir "$SKILLS_DIR" --expected-count 50
fi
