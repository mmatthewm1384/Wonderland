#!/usr/bin/env zsh
# Wonderland Hidden Files & Directories Module (cli/whidden.zsh)
# Provides: whidden [path], whidden -s [query], whidden mk <name> [parent-dir]

if ! (( $+functions[_wassert_exact_case] )); then
  _wassert_exact_case() {
    python3 - "$1" << 'PY_CASE_CHECK'
import os
import sys
from pathlib import Path

raw = os.path.expanduser(sys.argv[1])
p = Path(raw) if raw.startswith("/") else (Path.cwd() / raw)
parts = p.parts

cur = Path(parts[0])
for part in parts[1:]:
    if part in ("", "."):
        continue
    if part == "..":
        cur = cur.parent
        continue
    if cur.exists() and cur.is_dir():
        try:
            entries = os.listdir(cur)
        except OSError:
            entries = []
        if part not in entries:
            ci_hits = [e for e in entries if e.lower() == part.lower()]
            if ci_hits:
                sys.stderr.write(
                    f"Case mismatch: requested '{cur / part}', but on-disk path is '{cur / ci_hits[0]}'\n"
                )
                sys.exit(2)
    cur = cur / part
PY_CASE_CHECK
  }
fi

_whidden_mk() {
  local raw_name="${1:-}"
  local base="${2:-.}"
  if [[ -z "$raw_name" ]]; then
    print -u2 -- "Usage: whidden mk <name> [parent-dir]"
    return 1
  fi
  _wassert_exact_case "$base" || return 2
  local clean_name="${raw_name#.}"
  local target="$base/.$clean_name"
  mkdir -p "$target" || return 1
  print -r -- "$target"
}

whidden() {
  case "${1:-}" in
    mk|create)
      shift
      _whidden_mk "$@"
      return $?
      ;;
  esac

  local search_mode=0
  local search_query=""
  typeset -a roots

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -s|--search)
        search_mode=1
        shift
        if [[ $# -gt 0 && "$1" != -* ]]; then
          search_query="$1"
          shift
        fi
        ;;
      -h|--help)
        print -r -- "Usage: whidden [path]"
        print -r -- "       whidden -s [query]"
        print -r -- "       whidden mk <name> [parent-dir]"
        return 0
        ;;
      *)
        roots+=("$1")
        shift
        ;;
    esac
  done

  if (( ${#roots} == 0 )); then
    roots=(
      "/Users/wonderland/Wonderland"
    )
  fi
  typeset -a _wh_uniq=()
  local _wh_r
  for _wh_r in "${roots[@]}"; do
    (( ${_wh_uniq[(Ie)${_wh_r}]} == 0 )) && _wh_uniq+=("$_wh_r")
  done
  roots=("${_wh_uniq[@]}")

  local wroot_norm="${${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}:A}"
  local bdir="${WONDERLAND_BACKUP_DIR:-/Users/wonderland/Wonderland/.backups}"

  if (( search_mode )); then
    local rows
    rows="$(python3 - "$wroot_norm" "$bdir" "${roots[@]}" << 'PY_WHIDDEN_SEARCH'
import re
import sys
from pathlib import Path

wroot = Path(sys.argv[1]).resolve()
bdir = Path(sys.argv[2])
roots = [Path(p) for p in sys.argv[3:]]
stamp_re = re.compile(r"(\d{4})(\d{2})(\d{2})-(\d{2})(\d{2})(\d{2})")

all_baks = [p for p in bdir.rglob("*") if p.is_file() and (".bak" in p.name or ".backup" in p.name)] if bdir.exists() else []

for r in roots:
    if not r.exists():
        continue
    r_norm = r.resolve()
    scope = "WONDERLAND ROOT" if str(r_norm) == "/Users/wonderland/Wonderland" else ("REPO" if r_norm == wroot else r.name)
    for entry in sorted(r.iterdir(), key=lambda p: p.name):
        if not entry.name.startswith(".") or not entry.is_file():
            continue
        if r_norm == wroot:
            stem = f"wonderland{entry.name}"
        elif wroot in r_norm.parents:
            rel_d = str(r_norm.relative_to(wroot)).replace("/", ".")
            stem = f"wonderland.{rel_d}.{entry.name}"
        else:
            stem = entry.name

        matches = [
            b for b in all_baks
            if b.name.startswith(f".{stem}.") or b.name.startswith(f"{stem}.")
        ]
        if matches:
            matches.sort(key=lambda p: (p.stat().st_mtime, p.name), reverse=True)
            m = stamp_re.search(matches[0].name)
            latest = f"{m.group(1)}-{m.group(2)}-{m.group(3)} {m.group(4)}:{m.group(5)}:{m.group(6)}" if m else matches[0].name
            status = f"backups: {len(matches)} | latest: {latest}"
        else:
            status = "backups: 0"
        print(f"[{scope}] {entry}  ({status})")
PY_WHIDDEN_SEARCH
)"
    if (( $+commands[fzf] )) && [[ -t 1 ]]; then
      local picked
      picked="$(print -r -- "$rows" | fzf +i --prompt="whidden> " --query="$search_query" --height=45% --reverse)"
      [[ -n "$picked" ]] && print -r -- "$picked"
    elif [[ -n "$search_query" ]]; then
      print -r -- "$rows" | grep -F -- "$search_query"
    else
      print -r -- "$rows"
    fi
    return 0
  fi

  local r r_norm df df_base df_stem df_latest df_pretty label
  typeset -a df_matches dot_dirs dot_files
  integer df_count

  if (( ${#roots} > 1 )); then
    print -r -- ""
    print -r -- "whidden roots: [1] /Users/wonderland/Wonderland (\$HOME)  |  [2] /Users/wonderland/Wonderland (repo)"
  fi

  for r in "${roots[@]}"; do
    [[ -e "$r" ]] || { print -u2 -- "whidden: path not found: $r"; continue; }
    _wassert_exact_case "$r" || return 2
    r_norm="${r:A}"
    dot_dirs=("$r"/.*(N/))
    dot_dirs=(${dot_dirs:#*/.})
    dot_dirs=(${dot_dirs:#*/..})
    dot_files=("$r"/.*(N.))

    if [[ "$r_norm" == "/Users/wonderland/Wonderland" ]]; then
      label="WONDERLAND ROOT"
    elif [[ "$r_norm" == "$wroot_norm" ]]; then
      label="WONDERLAND ROOT"
    else
      label="PATH"
    fi

    print -r -- ""
    print -r -- "------------------------------------------------------------"
    print -r -- "[$label] $r  (dirs: ${#dot_dirs}, files: ${#dot_files})"
    print -r -- "------------------------------------------------------------"
    print -r -- "-- .dot directories --"
    ls -lhAd "$r"/.*(N/) 2>/dev/null | grep -vE '[[:space:]](\.|(\.\.))$'
    print -r -- "-- .dot files --"
    for df in "${dot_files[@]}"; do
      [[ -e "$df" ]] || continue
      ls -lhAd "$df" 2>/dev/null
      df_base="${df:t}"
      if [[ "$r_norm" == "$wroot_norm" ]]; then
        df_stem="wonderland${df_base}"
      elif [[ "$r_norm" == "$wroot_norm"/* ]]; then
        df_stem="wonderland.${${r_norm#${wroot_norm}/}//\//.}.${df_base}"
      else
        df_stem="$df_base"
      fi
      df_matches=(
        "$bdir"/*/".${df_stem}".[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9].*(N)
        "$bdir"/*/"${df_stem}".[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9].*(N)
      )
      df_count=${#df_matches}
      if (( df_count > 0 )); then
        df_latest="${${(On)df_matches}[1]}"
        df_pretty="$(python3 - "$df_latest" << 'PY_TS'
import re, sys
m = re.search(r"(\d{4})(\d{2})(\d{2})-(\d{2})(\d{2})(\d{2})", sys.argv[1])
print(f"{m.group(1)}-{m.group(2)}-{m.group(3)} {m.group(4)}:{m.group(5)}:{m.group(6)}" if m else "")
PY_TS
)"
        if [[ -n "$df_pretty" ]]; then
          print -r -- "    backups: ${df_count} | latest: ${df_pretty}"
        else
          print -r -- "    backups: ${df_count}"
        fi
      fi
    done
  done
}

# Backwards-compatible alias for former standalone wmkhidden
alias wmkhidden='whidden mk'
