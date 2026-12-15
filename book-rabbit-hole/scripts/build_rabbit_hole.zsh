#!/usr/bin/env zsh
set -euo pipefail

command -v pandoc >/dev/null 2>&1 || { echo "ERROR: pandoc not found in PATH" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 not found in PATH" >&2; exit 1; }

BOOK_ROOT="${1:-/Users/wonderland/Wonderland/book-rabbit-hole}"
SOURCE_MD="$BOOK_ROOT/manuscript/architecture-of-the-rabbit-hole-combined.md"
BUILD_DIR="$BOOK_ROOT/build"
EXPORT_DIR="$BOOK_ROOT/exports"
STAGED_MD="$BUILD_DIR/rabbit-hole-clean.md"

[[ -f "$SOURCE_MD" ]] || { echo "ERROR: Missing manuscript: $SOURCE_MD" >&2; exit 1; }
mkdir -p "$BUILD_DIR" "$EXPORT_DIR"

python3 - "$SOURCE_MD" "$STAGED_MD" <<'PYEOF'
import re
import sys
from pathlib import Path

src_path = Path(sys.argv[1])
out_path = Path(sys.argv[2])

raw = src_path.read_text(encoding="utf-8")
body = re.sub(r"^---\s*\n.*?\n---\s*\n", "", raw, count=1, flags=re.DOTALL)
# Convert ![[asset.png]] embeds into standard Markdown images
body = re.sub(r"!\[\[([^\]]+)\]\]", r"![](../assets/\1)", body)
# Strip Obsidian [!abstract] callout markers while preserving marginalia text
body = re.sub(r"^>\s*\[!abstract\]\s*", "> **Marginalia:** ", body, flags=re.MULTILINE)
body = re.sub(r"\[!abstract\]\s*", "", body)

out_path.write_text(body.strip() + "\n", encoding="utf-8")
print(f"Cleaned manuscript -> {out_path}")
PYEOF

EPUB_OUT="$EXPORT_DIR/architecture-of-the-rabbit-hole.epub"
PDF_OUT="$EXPORT_DIR/architecture-of-the-rabbit-hole-6x9.pdf"
COVER_IMG="$BOOK_ROOT/assets/rabbit-hole-epub-cover.png"

EPUB_ARGS=("$STAGED_MD" --toc --toc-depth=2 --metadata title="The Architecture of the Rabbit Hole" --metadata author="Matthew Ross Mahaney")
[[ -f "$COVER_IMG" ]] && EPUB_ARGS+=(--epub-cover-image="$COVER_IMG")
pandoc "${EPUB_ARGS[@]}" -o "$EPUB_OUT"

if command -v tectonic >/dev/null 2>&1; then
  pandoc "$STAGED_MD" \
    --toc --toc-depth=2 \
    --pdf-engine=tectonic \
    -V papersize=custom \
    -V geometry:"paperwidth=6in,paperheight=9in,top=0.75in,bottom=0.75in,inner=0.85in,outer=0.65in" \
    -V fontsize=11pt \
    -o "$PDF_OUT"
elif command -v weasyprint >/dev/null 2>&1; then
  pandoc "$STAGED_MD" --toc --toc-depth=2 --pdf-engine=weasyprint -o "$PDF_OUT"
fi

shasum -a 256 "$EPUB_OUT" $([[ -f "$PDF_OUT" ]] && printf "%s" "$PDF_OUT") | tee "$EXPORT_DIR/SHA256SUMS.txt"
