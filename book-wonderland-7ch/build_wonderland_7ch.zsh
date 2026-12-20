#!/usr/bin/env zsh
set -euo pipefail

BOOK_DIR="/Users/wonderland/Wonderland/book-wonderland-7ch"
SRC_DIR="/Users/wonderland/Wonderland/silent-silicon-md"
OUT_DIR="${BOOK_DIR}/exports"
CHAPTERS_DIR="${BOOK_DIR}/chapters"
CSS_FILE="${BOOK_DIR}/aura-epub.css"

mkdir -p "${OUT_DIR}"

chapters=("${CHAPTERS_DIR}"/*.md(N))
if (( ${#chapters[@]} == 0 )); then
  print -u2 "ERROR: no chapter markdown files found in ${CHAPTERS_DIR}"
  exit 1
fi

grep -rnE '!\[.*\]\(.*\)' "${CHAPTERS_DIR}" || true

STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "${STAGE_DIR}"' EXIT
mkdir -p "${STAGE_DIR}/chapters"
ln -sfn "${BOOK_DIR}/assets" "${STAGE_DIR}/assets"

staged_chapters=()
for ch in "${chapters[@]}"; do
  staged="${STAGE_DIR}/chapters/${ch:t}"
  sed 's|../assets/|assets/|g' "${ch}" > "${staged}"
  staged_chapters+=("${staged}")
done

pandoc \
  "${BOOK_DIR}/metadata.yaml.md" \
  "${staged_chapters[@]}" \
  --css="${CSS_FILE}" \
  --resource-path="${STAGE_DIR}:${BOOK_DIR}:${SRC_DIR}" \
  -o "${OUT_DIR}/wonderland-zero-daemon.epub"

pandoc \
  "${BOOK_DIR}/metadata.yaml.md" \
  "${staged_chapters[@]}" \
  --css="${CSS_FILE}" \
  --resource-path="${STAGE_DIR}:${BOOK_DIR}:${SRC_DIR}" \
  --pdf-engine=weasyprint \
  -o "${OUT_DIR}/wonderland-zero-daemon.pdf"

(
  cd "${OUT_DIR}"
  shasum -a 256 wonderland-zero-daemon.epub wonderland-zero-daemon.pdf > SHA256SUMS
  shasum -a 256 -c SHA256SUMS
)
