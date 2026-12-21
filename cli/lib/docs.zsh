#!/usr/bin/env zsh
set -euo pipefail

wl_docs_sync() {
  local root docs_dir index_file py_bin apply_flag=0
  root="$(_wl_root)"
  docs_dir="$root/docs"
  index_file="$docs_dir/INDEX.md"
  py_bin="$(_wl_venv_bin "$root" python3)"

  [[ "${1:-}" == "--apply" ]] && apply_flag=1
  [[ -d "$docs_dir" ]] || { print -u2 "[docs] missing directory: $docs_dir"; return 1; }

  "$py_bin" - "$docs_dir" "$index_file" "$apply_flag" <<'PY'
import pathlib
import re
import sys

docs_dir = pathlib.Path(sys.argv[1])
index_file = pathlib.Path(sys.argv[2])
apply_flag = sys.argv[3] == "1"

existing = index_file.read_text(encoding="utf-8") if index_file.exists() else ""

fm_match = re.match(r"^(---\n.*?\n---\n)", existing, flags=re.DOTALL)
frontmatter = fm_match.group(1).rstrip("\n") if fm_match else ""

epistemic_lines = [
    line for line in existing.splitlines()
    if any(tag in line for tag in ("[KNOWN]", "[INFERRED]", "[PROPOSED]", "[UNKNOWN]"))
]

rows = []
for md in sorted(docs_dir.rglob("*.md")):
    if md == index_file:
        continue
    rel = md.relative_to(docs_dir).with_suffix("").as_posix()
    title = rel
    for line in md.read_text(encoding="utf-8", errors="ignore").splitlines():
        if line.startswith("# "):
            title = line[2:].strip()
            break
    rows.append(f"| `wdoc {rel}` | {title} | `docs/{rel}.md` |")

out = []
if frontmatter:
    out.append(frontmatter)
out.extend([
    "# Wonderland Operational Docs Index",
    "",
    "| Command | Title | File |",
    "| :--- | :--- | :--- |",
    *rows,
])
if epistemic_lines:
    out.extend(["", *epistemic_lines])

rendered = "\n".join(out) + "\n"
if apply_flag:
    index_file.write_text(rendered, encoding="utf-8")
else:
    existing_lines = existing.splitlines()
    rendered_lines = rendered.splitlines()
    drift = sum(1 for a, b in zip(existing_lines, rendered_lines) if a != b)
    drift += abs(len(existing_lines) - len(rendered_lines))
    print(f"[PROPOSED] docs/INDEX.md drift lines: {drift} (pass --apply to write)")
PY

  if (( apply_flag )); then
    git -C "$root" diff --stat -- docs/INDEX.md
  fi
}
