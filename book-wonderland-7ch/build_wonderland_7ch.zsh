#!/usr/bin/env zsh
set -euo pipefail

BOOK_DIR="/Users/wonderland/Wonderland/book-wonderland-7ch"
SRC_DIR="/Users/wonderland/Wonderland/silent-silicon-md"
OUT_DIR="${BOOK_DIR}/exports"

mkdir -p "${OUT_DIR}"

# Pre-flight: check diagram links in mapped chapters if present
if ls "${BOOK_DIR}"/chapters/*.md >/dev/null 2>&1; then
  grep -rnE '!\[.*\]\(.*\)' "${BOOK_DIR}/chapters" || true
fi

# Compile EPUB and PDF using the book-wonderland-7ch metadata and CSS
pandoc \
  "${BOOK_DIR}/metadata.yaml.md" \
  "${BOOK_DIR}"/chapters/*.md \
  --css="${BOOK_DIR}/aura-epub.css.md" \
  --resource-path="${SRC_DIR}:${BOOK_DIR}" \
  -o "${OUT_DIR}/wonderland-zero-daemon.epub"

pandoc \
  "${BOOK_DIR}/metadata.yaml.md" \
  "${BOOK_DIR}"/chapters/*.md \
  --resource-path="${SRC_DIR}:${BOOK_DIR}" \
  -V geometry:paperwidth=6in \
  -V geometry:paperheight=9in \
  -V geometry:margin=0.75in \
  -o "${OUT_DIR}/wonderland-zero-daemon.pdf"

(
  cd "${OUT_DIR}"
  shasum -a 256 wonderland-zero-daemon.epub wonderland-zero-daemon.pdf > SHA256SUMS
  shasum -a 256 -c SHA256SUMS
)
