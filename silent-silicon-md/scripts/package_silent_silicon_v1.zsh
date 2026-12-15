#!/usr/bin/env zsh
set -euo pipefail

REPO_ROOT="/Users/wonderland/Wonderland/silent-silicon-md"
EXPORTS_DIR="${REPO_ROOT}/exports"
EPUB_FILE="${EXPORTS_DIR}/silent-silicon-zero-daemon.epub"
PDF_FILE="${EXPORTS_DIR}/silent-silicon-zero-daemon.pdf"
SUMS_FILE="${EXPORTS_DIR}/SHA256SUMS"
RELEASE_TAG="v1.0.0"
RELEASE_DIR="${REPO_ROOT}/releases/${RELEASE_TAG}"

TRIM_W="6.0"
TRIM_H="9.0"
PAPER="white"
PAGES_OVERRIDE=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --trim)
      TRIM_W="${2%%x*}"
      TRIM_H="${2##*x}"
      shift 2
      ;;
    --paper)
      PAPER="$2"
      shift 2
      ;;
    --pages)
      PAGES_OVERRIDE="$2"
      shift 2
      ;;
    *)
      print -u2 "Unknown option: $1"
      exit 1
      ;;
  esac
done

case "$PAPER" in
  white|color-std) PPI_THICK="0.002252" ;;
  cream)           PPI_THICK="0.002500" ;;
  color-prem)      PPI_THICK="0.002347" ;;
  *)
    print -u2 "Unsupported --paper '$PAPER' (use: white, cream, color-std, color-prem)"
    exit 1
    ;;
esac

[[ -f "$EPUB_FILE" ]] || { print -u2 "Missing EPUB: $EPUB_FILE"; exit 1; }
[[ -f "$PDF_FILE" ]] || { print -u2 "Missing PDF: $PDF_FILE"; exit 1; }
[[ -f "$SUMS_FILE" ]] || { print -u2 "Missing SHA256SUMS: $SUMS_FILE"; exit 1; }

print "==> 1. Verifying existing export checksums"
(cd "$EXPORTS_DIR" && shasum -a 256 -c "$SUMS_FILE")

print "==> 2. Validating EPUB"
if command -v epubcheck >/dev/null 2>&1; then
  epubcheck "$EPUB_FILE"
else
  print "WARNING: epubcheck not found in PATH; skipping EPUB schema check (install via: brew install epubcheck)"
fi

print "==> 3. Resolving PDF page count & KDP full-wrap dimensions"
if [[ -n "$PAGES_OVERRIDE" ]]; then
  PAGE_COUNT="$PAGES_OVERRIDE"
elif command -v pdfinfo >/dev/null 2>&1; then
  PAGE_COUNT="$(pdfinfo "$PDF_FILE" | awk '/^Pages:/ {print $2}')"
elif command -v swift >/dev/null 2>&1; then
  PAGE_COUNT="$(swift -e 'import PDFKit; let u = URL(fileURLWithPath: CommandLine.arguments[1]); print(PDFDocument(url: u)?.pageCount ?? 0)' "$PDF_FILE" 2>/dev/null || echo 0)"
else
  PAGE_COUNT="$(python3 - "$PDF_FILE" <<'PY'
import re, sys
data = open(sys.argv[1], "rb").read()
pages = re.findall(rb"/Type\s*/Page\b(?!/Pages\b)", data)
print(len(pages))
PY
)"

fi

[[ "$PAGE_COUNT" =~ '^[0-9]+$' && "$PAGE_COUNT" -gt 0 ]] || {
  print -u2 "Could not determine valid positive page count from PDF (got '$PAGE_COUNT'). Pass --pages <N>."
  exit 1
}

read -r SPINE_IN FULL_W_IN FULL_H_IN PX_W PX_H SPINE_TEXT_OK <<EOF
$(python3 - "$PAGE_COUNT" "$TRIM_W" "$TRIM_H" "$PPI_THICK" <<'PY'
import sys
pages = int(sys.argv[1])
trim_w = float(sys.argv[2])
trim_h = float(sys.argv[3])
thick = float(sys.argv[4])
bleed = 0.125

spine_in = pages * thick
full_w_in = bleed + trim_w + spine_in + trim_w + bleed
full_h_in = bleed + trim_h + bleed
px_w = round(full_w_in * 300)
px_h = round(full_h_in * 300)
spine_text_ok = "yes" if pages >= 79 else "no"
print(f"{spine_in:.4f} {full_w_in:.4f} {full_h_in:.4f} {px_w} {px_h} {spine_text_ok}")
PY
)
EOF

print "Pages: $PAGE_COUNT | Trim: ${TRIM_W}x${TRIM_H} in | Paper: $PAPER ($PPI_THICK in/pg)"
print "Spine width: ${SPINE_IN} in | Spine text allowed (>=79 pp): ${SPINE_TEXT_OK}"
print "Full cover (with 0.125 in bleed): ${FULL_W_IN} x ${FULL_H_IN} in (${PX_W} x ${PX_H} px at 300 DPI)"

print "==> 4. Staging ${RELEASE_TAG} release bundle and SHA-256 manifest"
mkdir -p "$RELEASE_DIR"
STAGE_NAME="silent-silicon-zero-daemon-${RELEASE_TAG}"
STAGE_DIR="${RELEASE_DIR}/${STAGE_NAME}"
rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR"

cp "$EPUB_FILE" "$PDF_FILE" "$STAGE_DIR/"

cat > "${STAGE_DIR}/kdp-cover-spec.json" <<JSON
{
  "release": "${RELEASE_TAG}",
  "trim_inches": { "width": ${TRIM_W}, "height": ${TRIM_H} },
  "page_count": ${PAGE_COUNT},
  "paper_profile": "${PAPER}",
  "per_page_thickness_inches": ${PPI_THICK},
  "bleed_inches_per_side": 0.125,
  "spine_width_inches": ${SPINE_IN},
  "spine_text_eligible": $( [[ "$SPINE_TEXT_OK" == "yes" ]] && print true || print false ),
  "full_cover_inches": { "width": ${FULL_W_IN}, "height": ${FULL_H_IN} },
  "canvas_300dpi_pixels": { "width": ${PX_W}, "height": ${PX_H} }
}
JSON

(
  cd "$STAGE_DIR"
  shasum -a 256 silent-silicon-zero-daemon.epub silent-silicon-zero-daemon.pdf kdp-cover-spec.json > SHA256SUMS
)

ZIP_PATH="${RELEASE_DIR}/${STAGE_NAME}.zip"
rm -f "$ZIP_PATH"
(
  cd "$RELEASE_DIR"
  zip -rq "${STAGE_NAME}.zip" "$STAGE_NAME"
)

shasum -a 256 "$ZIP_PATH" | tee "${RELEASE_DIR}/${STAGE_NAME}.zip.sha256"
print "Release ZIP ready: $ZIP_PATH"
