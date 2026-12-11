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

# Assemble and normalize Chapters 01-09 without mutating source files
python3 - "${SRC_DIR}" "${COMPILED_MD}" <<'PY'
import pathlib, re, sys

src_dir = pathlib.Path(sys.argv[1])
out_path = pathlib.Path(sys.argv[2])

chapter_files = sorted(
    p for p in (src_dir / "chapters").glob("0[1-9]-*.md")
    if not p.name.startswith("01-09-")
)

if len(chapter_files) != 9:
    raise SystemExit(f"Expected 9 chapters (01-09), found {len(chapter_files)}")

fm_re = re.compile(r"\A---\s*\n.*?\n---\s*\n+", re.DOTALL)
wikilink_re = re.compile(r"(?:\\?\[){2}(.+?)(?:\\?\]){2}", re.DOTALL)
callout_re = re.compile(r"^(>\s*)\[![A-Za-z0-9_-]+\][+-]?\s*(.*)$", re.MULTILINE)

def _resolve_wikilink(match):
    inner = match.group(1).strip()
    parts = inner.split("|", 1)
    if len(parts) == 2:
        return parts[1].strip()
    return inner.split("#", 1)[0].strip()

parts = []
total_words = 0

for chap in chapter_files:
    raw = chap.read_text(encoding="utf-8")
    body = fm_re.sub("", raw, count=1).strip()
    body = wikilink_re.sub(_resolve_wikilink, body)
    body = callout_re.sub(
        lambda m: f"{m.group(1)}**{m.group(2).strip()}**" if m.group(2).strip() else m.group(1).rstrip(),
        body,
    )
    wc = len(body.split())
    total_words += wc
    print(f"Assembled {chap.name}: {wc} words")
    parts.append(body)

out_path.write_text("\n\n---\n\n".join(parts) + "\n", encoding="utf-8")
print(f"Wrote {out_path} ({total_words} words across {len(chapter_files)} chapters)")
PY

# Fail early if leftover wikilink brackets or unclosed code fences appear
python3 - "${COMPILED_MD}" <<'PY'
import pathlib, sys

text = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
if "[[" in text or "]]" in text:
    raise SystemExit("Leftover [[ or ]] wikilink syntax found in compiled manuscript")

fence_count = sum(
    1 for line in text.splitlines()
    if line.lstrip().startswith("```") or line.lstrip().startswith("~~~")
)
if fence_count % 2 != 0:
    raise SystemExit(f"Unclosed code fence detected (count={fence_count})")
PY

PANDOC_ARGS=(
  "${COMPILED_MD}"
  --from=markdown+smart
  --toc
  --toc-depth=2
  --standalone
)

if [[ -f "${META_FILE}" ]]; then
  PANDOC_ARGS+=(--metadata-file="${META_FILE}")
fi

EPUB_ARGS=("${PANDOC_ARGS[@]}" -o "${EPUB_OUT}")
if [[ -f "${CSS_FILE}" ]]; then
  EPUB_ARGS+=(--css="${CSS_FILE}")
fi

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
  echo "Skipped PDF build: no supported engine (weasyprint, tectonic, xelatex, pdflatex) in PATH" >&2
fi

ls -lh "${EXPORT_DIR}"
shasum -a 256 "${EXPORT_DIR}"/*(N)
