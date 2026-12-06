#!/usr/bin/env zsh
set -euo pipefail

SRC_DIR="/Users/wonderland/Wonderland/silent-silicon-md"
SCRIPTS_DIR="${SRC_DIR}/scripts"
BUILD_DIR="${SRC_DIR}/build"
EXPORT_DIR="${SRC_DIR}/exports"
BACKUP_DIR="${SRC_DIR}/.archive-fix-20261204_1555"
COMPILED_MD="${BUILD_DIR}/manuscript-compiled.md"
META_FILE="${SRC_DIR}/metadata.yaml.md"
CSS_FILE="${SRC_DIR}/aura-epub.css.md"
EPUB_OUT="${EXPORT_DIR}/silent-silicon-zero-daemon.epub"

mkdir -p "${SCRIPTS_DIR}" "${BUILD_DIR}" "${EXPORT_DIR}" "${BACKUP_DIR}"

# Preserve script copy in scripts/ if manuscript-compiled.md in root holds Zsh code
if [[ -f "${SRC_DIR}/manuscript-compiled.md" ]] && head -n 1 "${SRC_DIR}/manuscript-compiled.md" | grep -q '^#!/usr/bin/env zsh'; then
  cp "${SRC_DIR}/manuscript-compiled.md" "${BACKUP_DIR}/root-manuscript-compiled.md.bak"
  mv "${SRC_DIR}/manuscript-compiled.md" "${SCRIPTS_DIR}/run_v3_export.zsh"
fi

# Back up and normalize metadata.yaml.md so colons in titles/values are safely quoted
if [[ -f "${META_FILE}" ]]; then
  cp "${META_FILE}" "${BACKUP_DIR}/metadata.yaml.md.bak"
  python3 - "${META_FILE}" <<'PY'
import pathlib, re, sys

p = pathlib.Path(sys.argv[1])
raw = p.read_text(encoding="utf-8")

# Quote unquoted scalar values containing ": " after key: or - key:
fixed_lines = []
for line in raw.splitlines():
    m = re.match(r"^(\s*(?:-\s*)?[A-Za-z0-9_-]+:\s*)(.+)$", line)
    if m:
        prefix, val = m.group(1), m.group(2).strip()
        is_quoted = (val.startswith('"') and val.endswith('"')) or (val.startswith("'") and val.endswith("'"))
        if not is_quoted and ": " in val:
            escaped = val.replace('"', '\\"')
            val = f'"{escaped}"'
        fixed_lines.append(f"{prefix}{val}")
    else:
        fixed_lines.append(line)

p.write_text("\n".join(fixed_lines) + ("\n" if raw.endswith("\n") else ""), encoding="utf-8")
print(f"Normalized {p}")
PY
fi

# Assemble all 9 chapters into build/manuscript-compiled.md
python3 - "${SRC_DIR}" "${COMPILED_MD}" <<'PY'
import pathlib, re, sys

src_dir = pathlib.Path(sys.argv[1])
out_path = pathlib.Path(sys.argv[2])

chapters = sorted(
    p for p in src_dir.glob("0[1-9]-*.md")
    if not p.name.startswith("01-09-")
)
if len(chapters) != 9:
    raise SystemExit(f"Expected 9 chapters (01-09), found {len(chapters)}")

fm_re = re.compile(r"\A---\s*\n.*?\n---\s*\n+", re.DOTALL)
alias_re = re.compile(r"\[\[[^\]\vert{}#]+(?:#[^\]|]+)?\|([^\]]+)\]\]", re.DOTALL)
plain_re = re.compile(r"\[\[([^\]\vert{}#]+)(?:#[^\]]+)?\]\]", re.DOTALL)
callout_re = re.compile(r"^(>\s*)\[![A-Za-z0-9_-]+\][+-]?\s*(.*)$", re.MULTILINE)

def clean_links(s: str) -> str:
    s = s.replace("\\[", "[").replace("\\]", "]")
    prev = None
    while prev != s:
        prev = s
        s = alias_re.sub(r"\1", s)
        s = plain_re.sub(r"\1", s)
    return s.replace("[[", "").replace("]]", "")

chunks = []
total_words = 0
for ch in chapters:
    body = fm_re.sub("", ch.read_text(encoding="utf-8"), count=1).strip()
    body = callout_re.sub(
        lambda m: f"{m.group(1)}**{m.group(2).strip()}**" if m.group(2).strip() else m.group(1).rstrip(),
        clean_links(body),
    )
    wc = len(body.split())
    total_words += wc
    print(f"  {ch.name}: {wc} words")
    chunks.append(body)

out_path.write_text("\n\n---\n\n".join(chunks) + "\n", encoding="utf-8")
print(f"Wrote {out_path} ({total_words} chapter body words)")
PY

# Validate compiled Markdown without nested character-class warnings
python3 - "${COMPILED_MD}" <<'PY'
import pathlib, sys

text = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
for idx, line in enumerate(text.splitlines(), 1):
    if "[[" in line or "]]" in line or "\\[" in line or "\\]" in line:
        raise SystemExit(f"Unstripped link syntax at line {idx}: {line}")

fences = sum(
    1 for line in text.splitlines()
    if line.lstrip().startswith("```") or line.lstrip().startswith("~~~")
)
if fences % 2 != 0:
    raise SystemExit(f"Unclosed code fence count: {fences}")

print(f"Validation passed: {len(text.split())} total words in compiled manuscript, {fences // 2} code blocks.")
PY

PANDOC_ARGS=("${COMPILED_MD}" --from=markdown+smart --toc --toc-depth=2 --standalone)
[[ -f "${META_FILE}" ]] && PANDOC_ARGS+=(--metadata-file="${META_FILE}")
EPUB_ARGS=("${PANDOC_ARGS[@]}" -o "${EPUB_OUT}")
[[ -f "${CSS_FILE}" ]] && EPUB_ARGS+=(--css="${CSS_FILE}")

pandoc "${EPUB_ARGS[@]}"
ls -lh "${EPUB_OUT}"
shasum -a 256 "${EPUB_OUT}"
