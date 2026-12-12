#!/usr/bin/env zsh
set -euo pipefail

REPO_ROOT="/Users/wonderland/Wonderland"
REMOTE_NAME="${WL_GDRIVE_REMOTE:-gdrive}"
REMOTE_INBOX="${WL_GDRIVE_INBOX:-Wonderland/Inbox}"
STAGE_DIR="${WL_SPEC_STAGE_DIR:-${REPO_ROOT}/.tmp-spec-stage}"
APPLY_PATCHES="${WL_SPEC_APPLY:-0}"

mkdir -p "$STAGE_DIR"

echo "Checking rclone remotes..."
rclone listremotes

echo "Pulling #spec candidates from ${REMOTE_NAME}:${REMOTE_INBOX} into ${STAGE_DIR}..."
rclone copy "${REMOTE_NAME}:${REMOTE_INBOX}" "$STAGE_DIR" \
  --include "*spec*" \
  --include "*.md" \
  --include "*.wlpatch" \
  --include "*.wlpatch.sha256" \
  --include "*.sha256" \
  --transfers 2 \
  --checkers 4

echo "Staged files:"
find "$STAGE_DIR" -maxdepth 3 -type f | sort

for py_file in "$STAGE_DIR"/**/*.py(N); do
  python3 -m py_compile "$py_file" && echo "SYNTAX OK: $py_file"
done

verify_wlpatch_sha256() {
  local patch_file="$1"
  local sum_file=""
  local expected_hash=""
  local actual_hash=""

  if [[ -f "${patch_file}.sha256" ]]; then
    sum_file="${patch_file}.sha256"
  elif [[ -f "${patch_file:r}.sha256" ]]; then
    sum_file="${patch_file:r}.sha256"
  else
    echo "ERROR: Missing SHA-256 sidecar for ${patch_file}" >&2
    return 1
  fi

  expected_hash="$(awk '{print tolower($1)}' "$sum_file")"
  if [[ ! "$expected_hash" =~ '^[0-9a-f]{64}$' ]]; then
    echo "ERROR: Invalid SHA-256 digest format in ${sum_file}" >&2
    return 1
  fi

  actual_hash="$(shasum -a 256 "$patch_file" | awk '{print tolower($1)}')"
  if [[ "$actual_hash" != "$expected_hash" ]]; then
    echo "ERROR: SHA-256 mismatch for ${patch_file} (expected ${expected_hash}, got ${actual_hash})" >&2
    return 1
  fi

  echo "SHA-256 OK: ${patch_file} -> ${actual_hash}"
}

for patch_file in "$STAGE_DIR"/**/*.wlpatch(N); do
  verify_wlpatch_sha256 "$patch_file"
  git -C "$REPO_ROOT" apply --check "$patch_file"
  echo "GIT APPLY CHECK OK: ${patch_file}"
  if [[ "$APPLY_PATCHES" == "1" ]]; then
    git -C "$REPO_ROOT" apply --index "$patch_file"
    echo "APPLIED PATCH: ${patch_file}"
  fi
done
