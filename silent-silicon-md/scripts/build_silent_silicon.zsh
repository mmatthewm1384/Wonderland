#!/usr/bin/env zsh
set -euo pipefail

command -v pandoc >/dev/null 2>&1 || { echo "ERROR: pandoc not found in PATH" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 not found in PATH" >&2; exit 1; }

BOOK_ROOT="${1:-/Users/wonderland/Wonderland/silent-silicon-md}"
CHAPTER_DIR="$BOOK_ROOT/chapters"
APPENDIX_DIR="$BOOK_ROOT/appendices"
BUILD_DIR="$BOOK_ROOT/build"
EXPORT_DIR="$BOOK_ROOT/exports"
STAGED_MD="$BUILD_DIR/manuscript-compiled.md"

SOURCES=(
  "$CHAPTER_DIR/01-zero-daemon-premise.md"
  "$CHAPTER_DIR/02-vfkit-arm64-microvms.md"
  "$CHAPTER_DIR/03-spsc-arm64-barriers.md"
  "$CHAPTER_DIR/04-merkle-dag-and-ttls.md"
  "$CHAPTER_DIR/05-verification-and-recovery.md"
  "$CHAPTER_DIR/06-guest-host-transports-ffi-tty.md"
  "$CHAPTER_DIR/07-zero-trust-federation-sync.md"
  "$CHAPTER_DIR/08-secret-hygiene-keychain-profiles.md"
  "$CHAPTER_DIR/09-terminal-ergonomics-cleanup-harnesses.md"
  "$CHAPTER_DIR/10-shared-table-zero-daemon-restraint.md"
  "$APPENDIX_DIR/appendix-a-epistemic-boundaries.md"
  "$APPENDIX_DIR/appendix-b-corridor-back-panel-notes.md"
  "$APPENDIX_DIR/appendix-c-build-epub-pdf-contract.md"
)

for src in "${SOURCES[@]}"; do
  [[ -f "$src" ]] || { echo "ERROR: Missing source file: $src" >&2; exit 1; }
done

mkdir -p "$BUILD_DIR" "$EXPORT_DIR"

python3 - "$STAGED_MD" "${SOURCES[@]}" <<'PYEOF'
import re
import sys
from pathlib import Path

out_path = Path(sys.argv[1])
sources = [Path(p) for p in sys.argv[2:]]

def clean_doc(path: Path) -> str:
    raw = path.read_text(encoding="utf-8")
    body = re.sub(r"^---\s*\n.*?\n---\s*\n", "", raw, count=1, flags=re.DOTALL)
    body = re.sub(r"\[\[[^\]|]+\|([^\]]+)\]\]", r"\1", body)
    body = re.sub(r"\[\[(?:[^\]/]+/)?([^\]]+)\]\]", r"\1", body)
    return body.strip() + "\n\n"

chunks = []
for src in sources:
    chunks.append(clean_doc(src))

out_path.write_text("\n".join(chunks), encoding="utf-8")
print(f"Staged {len(sources)} sections -> {out_path}")
PYEOF

EPUB_OUT="$EXPORT_DIR/silent-silicon-zero-daemon.epub"
PDF_OUT="$EXPORT_DIR/silent-silicon-zero-daemon.pdf"
META_FILE="$BUILD_DIR/metadata.yaml"
CSS_FILE="$BUILD_DIR/aura-epub.css"
COVER_IMG="$BOOK_ROOT/assets/silent-silicon-epub-cover.png"

PANDOC_ARGS=(-f markdown-tex_math_dollars "$STAGED_MD" --toc --toc-depth=2 --syntax-highlighting=idiomatic)
[[ -f "$META_FILE" ]] && PANDOC_ARGS+=(--metadata-file="$META_FILE")
[[ -f "$CSS_FILE" ]] && PANDOC_ARGS+=(--css="$CSS_FILE")
[[ -f "$COVER_IMG" ]] && PANDOC_ARGS+=(--epub-cover-image="$COVER_IMG")

pandoc "${PANDOC_ARGS[@]}" -o "$EPUB_OUT" --resource-path=".:/Users/wonderland/Wonderland/silent-silicon-md:/Users/wonderland/Wonderland/silent-silicon-md/assets:/Users/wonderland/Wonderland/silent-silicon-md/chapters:/Users/wonderland/Wonderland/silent-silicon-md/build"

if command -v weasyprint >/dev/null 2>&1; then
  pandoc -f markdown-tex_math_dollars "$STAGED_MD" --toc --toc-depth=2 --pdf-engine=weasyprint -o "$PDF_OUT" --resource-path=".:/Users/wonderland/Wonderland/silent-silicon-md:/Users/wonderland/Wonderland/silent-silicon-md/assets:/Users/wonderland/Wonderland/silent-silicon-md/chapters:/Users/wonderland/Wonderland/silent-silicon-md/build"
elif command -v tectonic >/dev/null 2>&1; then
  pandoc -f markdown-tex_math_dollars "$STAGED_MD" --toc --toc-depth=2 --pdf-engine=tectonic -o "$PDF_OUT" --resource-path=".:/Users/wonderland/Wonderland/silent-silicon-md:/Users/wonderland/Wonderland/silent-silicon-md/assets:/Users/wonderland/Wonderland/silent-silicon-md/chapters:/Users/wonderland/Wonderland/silent-silicon-md/build"
fi

shasum -a 256 "$EPUB_OUT" $([[ -f "$PDF_OUT" ]] && printf "%s" "$PDF_OUT") | tee "$EXPORT_DIR/SHA256SUMS"
cp "$EXPORT_DIR/SHA256SUMS" "$EXPORT_DIR/SHA256SUMS.txt"
