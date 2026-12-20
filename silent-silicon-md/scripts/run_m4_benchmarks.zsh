#!/usr/bin/env zsh
set -euo pipefail

SRC_DIR="/Users/wonderland/Wonderland/silent-silicon-md"
BUILD_DIR="${SRC_DIR}/build"
EXPORT_DIR="${SRC_DIR}/exports"
COMPILED_MD="${BUILD_DIR}/manuscript-compiled.md"
EPUB_OUT="${EXPORT_DIR}/silent-silicon-zero-daemon.epub"
PDF_OUT="${EXPORT_DIR}/silent-silicon-zero-daemon.pdf"
META_FILE="${SRC_DIR}/metadata.yaml.md"
CSS_FILE="${SRC_DIR}/aura-epub.css.md"

mkdir -p "${BUILD_DIR}" "${EXPORT_DIR}"

# 1. Validate Markdown structure (fences and stray wikilink brackets), not Python syntax
python3 - "${COMPILED_MD}" <<'PY'
import pathlib, re, sys

p = pathlib.Path(sys.argv[1])
if not p.is_file():
    raise SystemExit(f"Missing compiled manuscript: {p}")

text = p.read_text(encoding="utf-8")
bad_links = [
    f"  line {i}: {line}"
    for i, line in enumerate(text.splitlines(), 1)
    if re.search(r"\[|\]|\|\\\[|\\\]|\{|\}", line)
]
if bad_links:
    raise SystemExit("Stray wikilink/escape markers found:\n" + "\n".join(bad_links))

fences = [
    i for i, line in enumerate(text.splitlines(), 1)
    if line.lstrip().startswith("```") or line.lstrip().startswith("~~~")
]
if len(fences) % 2 != 0:
    raise SystemExit(f"Unclosed code fence detected (count={len(fences)}, lines={fences})")

print(f"Validated {p}: {len(text.split())} words, {len(fences)//2} closed code blocks, 0 stray wikilinks.")
PY

# 2. Render EPUB (and PDF if a PDF engine is installed) via Pandoc
PANDOC_ARGS=(
  "${COMPILED_MD}"
  --from=markdown+smart
  --toc
  --toc-depth=2
  --standalone
)
[[ -f "${META_FILE}" ]] && PANDOC_ARGS+=(--metadata-file="${META_FILE}")

EPUB_ARGS=("${PANDOC_ARGS[@]}" -o "${EPUB_OUT}")
[[ -f "${CSS_FILE}" ]] && EPUB_ARGS+=(--css="${CSS_FILE}")

pandoc "${EPUB_ARGS[@]}"
echo "Built EPUB: ${EPUB_OUT}"

PDF_ENGINE=""
for engine in weasyprint tectonic xelatex pdflatex; do
  if command -v "${engine}" >/dev/null 2>&1; then
    PDF_ENGINE="${engine}"
    break
  fi
done

if [[ -n "${PDF_ENGINE}" ]]; then
  pandoc "${PANDOC_ARGS[@]}" --pdf-engine="${PDF_ENGINE}" -o "${PDF_OUT}"
  echo "Built PDF (${PDF_ENGINE}): ${PDF_OUT}"
else
  echo "Skipped PDF build: no PDF engine (weasyprint, tectonic, xelatex, pdflatex) in PATH" >&2
fi

ls -lh "${EXPORT_DIR}"
shasum -a 256 "${EXPORT_DIR}"/*(N)
