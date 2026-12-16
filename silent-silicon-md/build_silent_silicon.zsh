#!/usr/bin/env zsh
set -euo pipefail

BOOK_ROOT="${1:-/Users/wonderland/Wonderland/silent-silicon-md}"
BUILD_DIR="$BOOK_ROOT/build"
EXPORT_DIR="$BOOK_ROOT/exports"
STAGED_MD="$BUILD_DIR/manuscript-compiled.md"
EPUB_OUT="$EXPORT_DIR/silent-silicon-zero-daemon.epub"
PDF_OUT="$EXPORT_DIR/silent-silicon-zero-daemon.pdf"
SHA_OUT="$EXPORT_DIR/SHA256SUMS"

# --- Failure & Trap Handling ---
TMP_WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/silent_silicon_build_XXXXXX")"
EPUB_TMP="$TMP_WORK_DIR/silent-silicon-zero-daemon.epub"
PDF_TMP="$TMP_WORK_DIR/silent-silicon-zero-daemon.pdf"
SHA_TMP="$TMP_WORK_DIR/SHA256SUMS"

cleanup() {
  local exit_code=$?
  if [[ -d "$TMP_WORK_DIR" && "$TMP_WORK_DIR" == *"/silent_silicon_build_"* ]]; then
    rm -rf "$TMP_WORK_DIR"
  fi
  exit "$exit_code"
}
trap cleanup EXIT

require_cmd() {
  local cmd="$1"
  command -v "$cmd" >/dev/null 2>&1 || {
    echo "ERROR: Required command not found in PATH: $cmd" >&2
    exit 1
  }
}

# Resolve a source markdown file across known layout locations
resolve_source() {
  local base_name="$1"
  shift
  local candidates=(
    "$BOOK_ROOT/chapters/$base_name"
    "$BOOK_ROOT/appendices/$base_name"
    "$BOOK_ROOT/$base_name"
  )
  local alt
  for alt in "$@"; do
    candidates+=(
      "$BOOK_ROOT/chapters/$alt"
      "$BOOK_ROOT/appendices/$alt"
      "$BOOK_ROOT/$alt"
    )
  done

  local candidate
  for candidate in "${candidates[@]}"; do
    if [[ -f "$candidate" ]]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done

  echo "ERROR: Missing required manuscript file for '$base_name' under $BOOK_ROOT" >&2
  exit 1
}

# --- Preconditions ---
require_cmd pandoc
require_cmd python3
require_cmd shasum

[[ -d "$BOOK_ROOT" ]] || {
  echo "ERROR: BOOK_ROOT does not exist: $BOOK_ROOT" >&2
  exit 1
}

CHAPTER_01="$(resolve_source "01-zero-daemon-premise.md")"
CHAPTER_02="$(resolve_source "02-vfkit-arm64-microvms.md")"
CHAPTER_03="$(resolve_source "03-spsc-arm64-barriers.md")"
CHAPTER_04="$(resolve_source "04-merkle-dag-and-ttls.md")"
CHAPTER_05="$(resolve_source "05-verification-and-recovery.md")"
CHAPTER_06="$(resolve_source "06-guest-host-transports-ffi-tty.md")"
CHAPTER_07="$(resolve_source "07-zero-trust-federation-sync.md")"
CHAPTER_08="$(resolve_source "08-secret-hygiene-keychain-profiles.md")"
CHAPTER_09="$(resolve_source "09-terminal-ergonomics-cleanup-harnesses.md")"
CHAPTER_10="$(resolve_source "10-shared-table-zero-daemon-restraint.md")"

APPENDIX_A="$(resolve_source "appendix-a-epistemic-boundaries.md" "shared-table-closing-arc.md")"
APPENDIX_B="$(resolve_source "appendix-b-corridor-back-panel-notes.md" "corridor-back-panel-notes.md")"
APPENDIX_C="$(resolve_source "appendix-c-build-epub-pdf-contract.md")"

ORDERED_SOURCES=(
  "$CHAPTER_01"
  "$CHAPTER_02"
  "$CHAPTER_03"
  "$CHAPTER_04"
  "$CHAPTER_05"
  "$CHAPTER_06"
  "$CHAPTER_07"
  "$CHAPTER_08"
  "$CHAPTER_09"
  "$CHAPTER_10"
  "$APPENDIX_A"
  "$APPENDIX_B"
  "$APPENDIX_C"
)

mkdir -p "$BUILD_DIR" "$EXPORT_DIR"

# --- Bundle & Audit Chapters 01-10 + Appendices A-C ---
python3 - "$STAGED_MD" "${ORDERED_SOURCES[@]}" <<'PYEOF'
import re
import sys
from pathlib import Path

staged_out = Path(sys.argv[1])
sources = [Path(p) for p in sys.argv[2:]]

frontmatter_re = re.compile(r"^---\s*\n.*?\n---\s*\n", re.DOTALL)
piped_wikilink_re = re.compile(r"\[\[[^\]|]+\|([^\]]+)\]\]")
plain_wikilink_re = re.compile(r"\[\[(?:[^\]/]+/)?([^\]]+)\]\]")
fence_re = re.compile(r"```.*?```", re.DOTALL)
word_re = re.compile(r"\b\w+\b")

def normalize_markdown(path: Path) -> str:
    text = path.read_text(encoding="utf-8")
    text = frontmatter_re.sub("", text, count=1)
    text = piped_wikilink_re.sub(r"\1", text)
    text = plain_wikilink_re.sub(r"\1", text)
    return text.strip() + "\n"

bundled_parts: list[str] = []
total_words_all = 0
prose_words_all = 0

print("Section Word Count Audit (Chapters 01-10 + Appendices A-C):")
print(f"{'Source File':<48} {'Total':>8} {'Prose':>8} {'Code':>8}")
print("-" * 76)

for src in sources:
    cleaned = normalize_markdown(src)
    total_words = len(word_re.findall(cleaned))
    prose_words = len(word_re.findall(fence_re.sub(" ", cleaned)))
    code_words = max(0, total_words - prose_words)

    total_words_all += total_words
    prose_words_all += prose_words

    print(f"{src.name:<48} {total_words:>8} {prose_words:>8} {code_words:>8}")
    bundled_parts.append(f"<!-- source: {src.name} -->\n\n{cleaned}")

print("-" * 76)
print(
    f"{'TOTAL BUNDLED MANUSCRIPT':<48} "
    f"{total_words_all:>8} {prose_words_all:>8} "
    f"{max(0, total_words_all - prose_words_all):>8}"
)

staged_out.write_text("\n\n".join(bundled_parts) + "\n", encoding="utf-8")
PYEOF

# --- Optional Metadata & AURA CSS ---
PANDOC_COMMON_ARGS=(
  -f markdown-tex_math_dollars
  "$STAGED_MD"
  --resource-path="$BOOK_ROOT:$BOOK_ROOT/chapters:$BOOK_ROOT/assets:$BUILD_DIR"
  --toc
  --toc-depth=3
  --syntax-highlighting=idiomatic
)

for meta_candidate in "$BOOK_ROOT/metadata.yaml" "$BOOK_ROOT/metadata.yaml.md" "$BUILD_DIR/metadata.yaml"; do
  if [[ -f "$meta_candidate" ]]; then
    PANDOC_COMMON_ARGS+=(--metadata-file="$meta_candidate")
    break
  fi
done

for css_candidate in "$BOOK_ROOT/aura-epub.css" "$BUILD_DIR/aura-epub.css"; do
  if [[ -f "$css_candidate" ]]; then
    PANDOC_COMMON_ARGS+=(--css="$css_candidate")
    break
  fi
done

# --- Compile EPUB ---
pandoc "${PANDOC_COMMON_ARGS[@]}" -o "$EPUB_TMP"
[[ -s "$EPUB_TMP" ]] || {
  echo "ERROR: Generated EPUB is empty: $EPUB_TMP" >&2
  exit 1
}

# --- Compile PDF ---
PDF_ENGINE=""
if command -v weasyprint >/dev/null 2>&1; then
  PDF_ENGINE="weasyprint"
elif command -v tectonic >/dev/null 2>&1; then
  PDF_ENGINE="tectonic"
elif command -v typst >/dev/null 2>&1; then
  PDF_ENGINE="typst"
else
  echo "ERROR: No supported PDF engine (weasyprint, tectonic, or typst) found in PATH" >&2
  exit 1
fi

pandoc "${PANDOC_COMMON_ARGS[@]}" --pdf-engine="$PDF_ENGINE" -o "$PDF_TMP"
[[ -s "$PDF_TMP" ]] || {
  echo "ERROR: Generated PDF is empty: $PDF_TMP" >&2
  exit 1
}

# --- Atomically Publish Exports & Emit SHA-256 Digests ---
mv -f "$EPUB_TMP" "$EPUB_OUT"
mv -f "$PDF_TMP" "$PDF_OUT"

(
  cd "$EXPORT_DIR"
  shasum -a 256 "silent-silicon-zero-daemon.epub" "silent-silicon-zero-daemon.pdf" | tee "$SHA_TMP"
)
mv -f "$SHA_TMP" "$SHA_OUT"

echo ""
echo "Published Artifacts ($EXPORT_DIR):"
ls -lh "$EPUB_OUT" "$PDF_OUT" "$SHA_OUT"
