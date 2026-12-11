#!/usr/bin/env zsh
set -euo pipefail

REPO_ROOT="/Users/wonderland/Wonderland"
REMOTE_NAME="${WL_GDRIVE_REMOTE:-gdrive}"
REMOTE_INBOX="${WL_GDRIVE_INBOX:-Wonderland/Inbox}"
STAGE_DIR="${WL_SPEC_STAGE_DIR:-${REPO_ROOT}/.tmp-spec-stage}"

mkdir -p "$STAGE_DIR"

echo "Checking rclone remotes..."
rclone listremotes

echo "Pulling #spec candidates from ${REMOTE_NAME}:${REMOTE_INBOX} into ${STAGE_DIR}..."
rclone copy "${REMOTE_NAME}:${REMOTE_INBOX}" "$STAGE_DIR" \
  --include "*spec*" \
  --include "*.md" \
  --include "*.wlpatch" \
  --transfers 2 \
  --checkers 4

echo "Staged files:"
find "$STAGE_DIR" -maxdepth 3 -type f | sort

for py_file in "$STAGE_DIR"/**/*.py(N); do
  python3 -m py_compile "$py_file" && echo "SYNTAX OK: $py_file"
done
