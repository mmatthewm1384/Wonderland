#!/usr/bin/env zsh
# Wonderland Backup & Restore Module (cli/wbackup.zsh)
# Provides: wbackup, wbackup ls [filter], wrestore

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

_wbackup_list() {
  local bdir="${WONDERLAND_BACKUP_DIR:-/Users/wonderland/Wonderland/.backups}"
  local filter="${1:-}"
  local docs_py="${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}/.venv-docs/bin/python"
  [[ -x "$docs_py" ]] || docs_py="python3"

  [[ -d "$bdir" ]] || { print -u2 -- "wbackup ls: directory not found: $bdir"; return 1; }

  "$docs_py" - "$bdir" "$filter" << 'PY_VIEW'
import re
import sys
from datetime import datetime
from pathlib import Path

root = Path(sys.argv[1])
flt = sys.argv[2].strip()

def fmt_size(n: int) -> str:
    for unit in ("B", "K", "M", "G"):
        if n < 1024 or unit == "G":
            return f"{n}{unit}" if unit == "B" else f"{n:.1f}{unit}"
        n /= 1024.0

items = []
for p in root.rglob("*"):
    if not p.is_file():
        continue
    if ".bak" not in p.name and ".backup" not in p.name:
        continue
    cat = p.parent.name if p.parent != root else "other"
    rel = f"{cat}/{p.name}"
    if flt and flt not in rel:
        continue
    st = p.stat()
    items.append((cat, p.name, st.st_mtime, st.st_size, p))

if not items:
    msg = f"No backups matching '{flt}'." if flt else "No backups found."
    print(msg)
    raise SystemExit(0)

by_cat = {}
for cat, name, mtime, size, path in items:
    by_cat.setdefault(cat, []).append((mtime, name, size, path))

idx = 1
for cat in ("shell", "cli", "notes", *[c for c in sorted(by_cat) if c not in ("shell", "cli", "notes")]):
    entries = by_cat.get(cat)
    if not entries:
        continue
    entries.sort(
        key=lambda x: (
            x[0],
            int("".join(re.findall(r"(\d{8})[-_](\d{6})", x[1])[0]))
            if re.findall(r"(\d{8})[-_](\d{6})", x[1])
            else 0,
            x[1],
        ),
        reverse=True,
    )
    print(f"[{cat}] ({len(entries)})")
    for mtime, name, size, _ in entries:
        ts = datetime.fromtimestamp(mtime).strftime("%Y-%m-%d %H:%M")
        print(f"  {idx:>2}. {name:<58} {fmt_size(size):>6}  {ts}")
        idx += 1
PY_VIEW
}

wbackup() {
  case "${1:-}" in
    ls|list)
      shift
      _wbackup_list "$@"
      return $?
      ;;
    -h|--help)
      print -r -- "Usage: wbackup [-v|--verbose] [target ...]"
      print -r -- "       wbackup ls [filter]"
      return 0
      ;;
  esac

  local bdir="${WONDERLAND_BACKUP_DIR:-/Users/wonderland/Wonderland/.backups}"
  local wroot="${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"
  local keep_n=5
  local verbose=0
  local docs_py="${wroot}/.venv-docs/bin/python"
  [[ -x "$docs_py" ]] || docs_py="python3"
  local _wb_pruned=0

  _wbackup_prune() {
    [[ -d "$bdir" ]] || return 0
    local limit="${2:-$keep_n}"
    "$docs_py" - "$bdir" "$limit" << 'PY_INNER'
import re
import sys
from collections import defaultdict
from pathlib import Path

root = Path(sys.argv[1])
keep_n = int(sys.argv[2])

stamp_re = re.compile(r"(\d{8})[-_](\d{6})")
group_strip_re = re.compile(r"(?:\.\d{8}[-_](\d{6})?)?(?:\.bak|\.backup).*$")

def item_key(p: Path) -> str:
    if p.name.startswith(".zshrc"):
        return ".zshrc"
    return group_strip_re.sub("", p.name).lstrip(".")

def sort_key(p: Path):
    m = stamp_re.search(p.name)
    stamp_val = int(f"{m.group(1)}{m.group(2)}") if m else 0
    return (p.stat().st_mtime, stamp_val, p.name)

groups = defaultdict(list)
for p in root.rglob("*"):
    if not p.is_file():
        continue
    if ".bak" not in p.name and ".backup" not in p.name:
        continue
    groups[(p.parent, item_key(p))].append(p)

removed = 0
for (_, _), files in groups.items():
    files_sorted = sorted(files, key=sort_key, reverse=True)
    for old in files_sorted[keep_n:]:
        old.unlink()
        removed += 1

if removed:
    print(f"Pruned {removed} old backup(s) (keeping newest {keep_n} per item).")
PY_INNER
  }

  _wbackup_always_prune() {
    (( _wb_pruned )) && return 0
    _wb_pruned=1
    if [[ -n "${bdir:-}" && -d "${bdir:-}" ]]; then
      _wbackup_prune "$bdir" "${keep_n:-5}"
    fi
  }
  trap '_wbackup_always_prune' EXIT

  typeset -a args
  args=()
  local arg
  for arg in "$@"; do
    _wassert_exact_case "$arg" || return 2
    case "$arg" in
      -v|--verbose) verbose=1 ;;
      *) args+=("$arg") ;;
    esac
  done
  set -- "${args[@]}"

  _wshort_src() {
    local p="$1"
    if [[ "$p" == "$HOME"/* ]]; then
      print -r -- "~/${p#$HOME/}"
    else
      print -r -- "$p"
    fi
  }

  _wbackup_resolve() {
    local p="$1"
    if [[ "$p" == ~/* ]]; then
      p="${HOME}/${p#~/}"
    fi
    if [[ -e "$p" ]]; then
      print -r -- "$p"
      return 0
    elif [[ "$p" != /* ]]; then
      case "$p" in
        .zshrc|.zshrc.*|.zshenv|.zprofile|.zlogin|.zlogout|.profile|.bash_profile|.bashrc|.tmux.conf|.inputrc|.iterm2_shell_integration.zsh|.gitconfig|.gitignore_global|.gitattributes|.claude.json)
          if [[ -e "$HOME/$p" ]]; then
            print -r -- "$HOME/$p"
            return 0
          fi
          ;;
      esac
      if [[ -e "$wroot/$p" ]]; then
        print -r -- "$wroot/$p"
        return 0
      elif [[ -e "$PWD/$p" ]]; then
        print -r -- "$PWD/$p"
        return 0
      elif [[ -e "$bdir/$p" ]]; then
        print -r -- "$bdir/$p"
        return 0
      fi
    fi
    return 1
  }

  _wbackup_one() {
    local target="$1"
    local category="${2:-}"
    local print_mode="${3:-inline}"
    local abs_target="${target:A}"
    local base_name="${abs_target:t}"
    local save_name="$base_name"

    if [[ "$abs_target" == "${wroot:A}"/* ]]; then
      local rel_path="${abs_target#${wroot:A}/}"
      local flat_rel="${rel_path//\//.}"
      if [[ "$flat_rel" == .* ]]; then
        save_name="wonderland${flat_rel}"
      else
        save_name="wonderland.${flat_rel}"
      fi
    elif [[ "$abs_target" == "$HOME/.ssh/config" ]]; then
      save_name="ssh.config"
    elif [[ "$abs_target" == "$HOME/.config/"* ]]; then
      local cfg_rel="${abs_target#$HOME/.config/}"
      save_name="config.${cfg_rel//\//.}"
    fi

    if [[ -z "$category" ]]; then
      case "$abs_target" in
        "$HOME/.ssh/config"|"$HOME/.config/git/"*|"$HOME/.config/gh/"*|"$HOME/.config/buildkit/"*|"$HOME/.config/containerd/"*|"$HOME/.config/containers/"*|"$HOME/.config/micro/"*)
          category="cli"
          ;;
        "$HOME/.config/starship.toml"|*/.config/*)
          category="shell"
          ;;
      esac
    fi

    if [[ -z "$category" ]]; then
      case "$base_name" in
        .DS_Store|.CFUserTextEncoding|.zcompdump*|.zsh_history*|.bash_history*|.python_history|.coverage|coverage.xml|.stfolder|.rootfs.built|.pwd.lock|.cagent_first_run|*.log)
          return 2
          ;;
        .zshrc|.zshrc.*|.zshenv|.zprofile|.zlogin|.zlogout|.profile|.bash_profile|.bashrc|.tcshrc|.tmux.conf|.inputrc|.iterm2_shell_integration.zsh|.starship.toml|starship.toml)
          category="shell"
          ;;
        GEMINI.md|AGENTS.md|CLAUDE.md|.cursorrules|*.md)
          category="notes"
          ;;
        .gitconfig|.gitignore_global|.gitattributes|.npmrc|.yarnrc|.yarnrc.yml|.pypirc|.uv.toml|.claude.json|.env|.env.*|.gitignore|.dockerignore|.editorconfig|.flake8|.pylintrc|.ruff.toml|ruff.toml|rustfmt.toml|clippy.toml|.pre-commit-config.yaml|Cargo.toml|pyproject.toml|Makefile|*.mk|requirements.txt|buildkitd.toml|config.toml|podman-connections.json|bindings.json|settings.json)
          category="cli"
          ;;
        *)
          case "$abs_target" in
            */.iterm2/*|*/.cfg/*|*/shell/*) category="shell" ;;
            */notes/*) category="notes" ;;
            *) category="cli" ;;
          esac
          ;;
      esac
    fi

    case "$category" in
      cli|notes|shell) ;;
      *)
        print -u2 -- "wbackup: unknown category '$category' (use cli, notes, or shell)"
        return 1
        ;;
    esac

    local dest_dir="$bdir/$category"
    _wassert_exact_case "$dest_dir" || return 2
    mkdir -p "$dest_dir"

    local stamp dest
    stamp=$(date "+%Y%m%d-%H%M%S")
    local hidden_name="$save_name"
    [[ "$hidden_name" == .* ]] || hidden_name=".${hidden_name}"
    dest="$dest_dir/${hidden_name}.${stamp}.bak"
    cp -p "$target" "$dest" || return 1

    if [[ "$print_mode" == "grouped" ]]; then
      local line
      if [[ $verbose -eq 1 ]]; then
        line="  - $target -> $dest"
      else
        line="  - $(_wshort_src "$target") -> .backups/$category/${save_name}.${stamp}.bak"
      fi
      case "$category" in
        shell) _wb_shell_lines+=("$line") ;;
        cli)   _wb_cli_lines+=("$line") ;;
        notes) _wb_notes_lines+=("$line") ;;
      esac
    else
      if [[ $verbose -eq 1 ]]; then
        print -r -- "Backed up '$target' -> '$dest'"
      else
        print -r -- "Backed up $(_wshort_src "$target") -> .backups/$category/${save_name}.${stamp}.bak"
      fi
    fi
  }

  # 1. Explicit target(s)
  if [[ $# -gt 0 ]]; then
    local -a custom_files=()
    local req_arg resolved_path item_file
    for req_arg in "$@"; do
      resolved_path="$(_wbackup_resolve "$req_arg")" || {
        print -u2 -- "wbackup: target not found: $req_arg"
        return 1
      }
      if [[ -f "$resolved_path" ]]; then
        custom_files+=("$resolved_path")
      elif [[ -d "$resolved_path" ]]; then
        while IFS= read -r item_file; do
          [[ -n "$item_file" ]] && custom_files+=("$item_file")
        done < <(
          find "$resolved_path" -type f \
            ! -path "*/.git/*" \
            ! -path "*/.backups/*" \
            ! -path "*/__pycache__/*" \
            ! -name "*.bak" \
            ! -name "*.backup" 2>/dev/null | sort
        )
      fi
    done

    typeset -a _wb_shell_lines _wb_cli_lines _wb_notes_lines
    _wb_shell_lines=()
    _wb_cli_lines=()
    _wb_notes_lines=()
    local cf backed=0
    for cf in "${custom_files[@]}"; do
      [[ -f "$cf" ]] || continue
      _wbackup_one "$cf" "" "grouped" && (( backed++ ))
    done

    if (( ${#_wb_shell_lines[@]} )); then
      print -r -- "[shell] (${#_wb_shell_lines[@]})"
      printf '%s\n' "${_wb_shell_lines[@]}"
    fi
    if (( ${#_wb_cli_lines[@]} )); then
      print -r -- "[cli] (${#_wb_cli_lines[@]})"
      printf '%s\n' "${_wb_cli_lines[@]}"
    fi
    if (( ${#_wb_notes_lines[@]} )); then
      print -r -- "[notes] (${#_wb_notes_lines[@]})"
      printf '%s\n' "${_wb_notes_lines[@]}"
    fi

    _wbackup_always_prune
    print -r -- "Done: ${backed} backed up (keep newest ${keep_n} per item)."
    return 0
  fi

  # 2. Full default sweep (no positional args)
  typeset -a dot_targets
  dot_targets=(
    "/Users/wonderland/Wonderland/.zshrc"
    "/Users/wonderland/Wonderland/.zshenv"
    "/Users/wonderland/Wonderland/.zprofile"
    "/Users/wonderland/Wonderland/.zlogin"
    "/Users/wonderland/Wonderland/.zlogout"
    "/Users/wonderland/Wonderland/.profile"
    "/Users/wonderland/Wonderland/.bashrc"
    "/Users/wonderland/Wonderland/.bash_profile"
    "/Users/wonderland/Wonderland/.inputrc"
    "/Users/wonderland/Wonderland/.tmux.conf"
    "/Users/wonderland/Wonderland/.starship.toml"
    "/Users/wonderland/Wonderland/.config/starship.toml"
    "/Users/wonderland/Wonderland/.iterm2_shell_integration.zsh"
    "/Users/wonderland/Wonderland/.ssh/config"
    "/Users/wonderland/Wonderland/.gitconfig"
    "/Users/wonderland/Wonderland/.gitignore_global"
    "/Users/wonderland/Wonderland/.gitattributes"
    "/Users/wonderland/Wonderland/.config/git/config"
    "/Users/wonderland/Wonderland/.config/git/ignore"
    "/Users/wonderland/Wonderland/.config/gh/config.yml"
    "/Users/wonderland/Wonderland/.config/gh/hosts.yml"
    "/Users/wonderland/Wonderland/.config/buildkit/buildkitd.toml"
    "/Users/wonderland/Wonderland/.config/containerd/config.toml"
    "/Users/wonderland/Wonderland/.config/containers/podman-connections.json"
    "/Users/wonderland/Wonderland/.config/micro/bindings.json"
    "/Users/wonderland/Wonderland/.config/micro/settings.json"
    "/Users/wonderland/Wonderland/.npmrc"
    "/Users/wonderland/Wonderland/.yarnrc"
    "/Users/wonderland/Wonderland/.yarnrc.yml"
    "/Users/wonderland/Wonderland/.pypirc"
    "/Users/wonderland/Wonderland/.uv.toml"
    "/Users/wonderland/Wonderland/.claude.json"
    "/Users/wonderland/Wonderland/.editorconfig"
    "/Users/wonderland/Wonderland/.env"
    "/Users/wonderland/Wonderland/.env.local"
    "${wroot}/.env"
    "${wroot}/.env.local"
    "${wroot}/.gitignore"
    "${wroot}/.gitattributes"
    "${wroot}/.dockerignore"
    "${wroot}/.editorconfig"
    "${wroot}/.flake8"
    "${wroot}/.pylintrc"
    "${wroot}/.ruff.toml"
    "${wroot}/ruff.toml"
    "${wroot}/rustfmt.toml"
    "${wroot}/clippy.toml"
    "${wroot}/Cargo.toml"
    "${wroot}/pyproject.toml"
    "${wroot}/Makefile"
    "${wroot}/requirements.txt"
    "${wroot}/.pre-commit-config.yaml"
    "${wroot}/GEMINI.md"
    "${wroot}/AGENTS.md"
    "${wroot}/CLAUDE.md"
    "${wroot}/.cursorrules"
  )

  local nested_file
  while IFS= read -r nested_file; do
    [[ -n "$nested_file" ]] && dot_targets+=("$nested_file")
  done < <(
    find "$wroot" -mindepth 2 \
      \( -name "Makefile" -o -name "*.mk" -o -name ".gitignore" \
         -o -name "GEMINI.md" -o -name "AGENTS.md" -o -name "CLAUDE.md" -o -name ".cursorrules" \
         -o -name "Cargo.toml" -o -name "pyproject.toml" -o -name "rustfmt.toml" -o -name "clippy.toml" \
         -o -name "ruff.toml" -o -name ".env" -o -name ".env.*" \) \
      ! -path "*/.venv*" ! -path "*/venv/*" ! -path "*/.git/*" ! -path "*/.backups/*" \
      ! -path "*/.build/*" ! -path "*/build/*" ! -path "*/target/*" ! -path "*/__pycache__/*" \
      ! -path "*/.mypy_cache/*" ! -path "*/.pytest_cache/*" ! -path "*/.ruff_cache/*" \
      ! -path "*/node_modules/*" 2>/dev/null | sort
  )

  local cli_root="${wroot}/cli"
  local cli_file
  if [[ -d "$cli_root" ]]; then
    while IFS= read -r cli_file; do
      [[ -n "$cli_file" ]] && dot_targets+=("$cli_file")
    done < <(
      find "$cli_root" -type f \
        ! -path "*/__pycache__/*" \
        ! -name "*.bak" \
        ! -name "*.backup" 2>/dev/null | sort
    )
  fi

  typeset -a _wb_shell_lines _wb_cli_lines _wb_notes_lines
  _wb_shell_lines=()
  _wb_cli_lines=()
  _wb_notes_lines=()

  local f backed=0
  for f in "${dot_targets[@]}"; do
    if [[ -f "$f" ]]; then
      _wbackup_one "$f" "" "grouped" && (( backed++ ))
    fi
  done

  if (( ${#_wb_shell_lines[@]} )); then
    print -r -- "[shell] (${#_wb_shell_lines[@]})"
    printf '%s\n' "${_wb_shell_lines[@]}"
  fi
  if (( ${#_wb_cli_lines[@]} )); then
    print -r -- "[cli] (${#_wb_cli_lines[@]})"
    printf '%s\n' "${_wb_cli_lines[@]}"
  fi
  if (( ${#_wb_notes_lines[@]} )); then
    print -r -- "[notes] (${#_wb_notes_lines[@]})"
    printf '%s\n' "${_wb_notes_lines[@]}"
  fi

  _wbackup_always_prune
  print -r -- "Done: ${backed} backed up (keep newest ${keep_n} per item). Use 'wbackup -v' for full paths."
  return 0
}

wrestore() {
  local bdir="${WONDERLAND_BACKUP_DIR:-/Users/wonderland/Wonderland/.backups}"
  local wroot="${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"
  local docs_py="${wroot}/.venv-docs/bin/python"
  [[ -x "$docs_py" ]] || docs_py="python3"

  if [[ $# -eq 0 || "${1:-}" == "-s" || "${1:-}" == "--search" ]]; then
    local _wr_query=""
    [[ "${1:-}" == "-s" || "${1:-}" == "--search" ]] && _wr_query="${2:-}"
    local _wr_list
    _wr_list="$(python3 - "$bdir" << 'PY_WR_SEARCH'
import re
import sys
from pathlib import Path

bdir = Path(sys.argv[1])
stamp_re = re.compile(r"(\d{4})(\d{2})(\d{2})-(\d{2})(\d{2})(\d{2})")
items = []
for p in bdir.rglob("*"):
    if not p.is_file() or (".bak" not in p.name and ".backup" not in p.name):
        continue
    m = stamp_re.search(p.name)
    ts = f"{m.group(1)}-{m.group(2)}-{m.group(3)} {m.group(4)}:{m.group(5)}:{m.group(6)}" if m else "unknown-time"
    rel = str(p.relative_to(bdir))
    items.append((p.stat().st_mtime, ts, rel, str(p)))

items.sort(key=lambda x: (x[0], x[1]), reverse=True)
for _mt, ts, rel, full in items:
    print(f"{ts}  |  {rel}\t{full}")
PY_WR_SEARCH
)"
    if [[ -z "$_wr_list" ]]; then
      print -u2 -- "wrestore: no backups found in $bdir"
      return 1
    fi
    if (( $+commands[fzf] )) && [[ -t 1 ]]; then
      local _wr_pick
      _wr_pick="$(print -r -- "$_wr_list" | fzf +i --delimiter=$'\t' --with-nth=1 --prompt="wrestore> " --query="$_wr_query" --height=50% --reverse)"
      [[ -z "$_wr_pick" ]] && return 130
      set -- "${_wr_pick#*$'\t'}"
    else
      if [[ -n "$_wr_query" ]]; then
        print -r -- "$_wr_list" | cut -f1 | grep -F -- "$_wr_query"
      else
        print -r -- "$_wr_list" | cut -f1 | head -n 25
      fi
      return 0
    fi
  fi

  local query=""
  local rank=1
  local explicit_dest=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -h|--help)
        print -r -- "Usage: wrestore [-s|--search [query]]"
        print -r -- "       wrestore <name-or-filter> [rank] [--to <target-path>]"
        print -r -- "       wrestore <backup-file-path> [--to <target-path>]"
        return 0
        ;;
      --to)
        shift
        [[ $# -gt 0 ]] || { print -u2 -- "wrestore: --to requires a destination path"; return 1; }
        _wassert_exact_case "$1" || return 2
        explicit_dest="$1"
        ;;
      --to=*)
        explicit_dest="${1#--to=}"
        _wassert_exact_case "$explicit_dest" || return 2
        ;;
      *)
        if [[ -z "$query" ]]; then
          query="$1"
        elif [[ "$1" == <-> ]]; then
          rank="$1"
        elif [[ -z "$explicit_dest" ]]; then
          explicit_dest="$1"
        else
          print -u2 -- "wrestore: unexpected argument '$1'"
          return 1
        fi
        ;;
    esac
    shift
  done

  if [[ -z "$query" ]]; then
    print -u2 -- "wrestore: Usage: wrestore <name-or-filter> [rank] [--to <target-path>]"
    return 1
  fi

  [[ -d "$bdir" ]] || { print -u2 -- "wrestore: backup directory not found: $bdir"; return 1; }

  local resolved_bak
  resolved_bak="$("$docs_py" - "$bdir" "$wroot" "$query" "$rank" << 'PY_FIND'
import sys
from pathlib import Path

bdir = Path(sys.argv[1]).resolve()
wroot = Path(sys.argv[2]).resolve()
query = sys.argv[3]
rank = max(1, int(sys.argv[4]))

def is_backup_file(p: Path) -> bool:
    return p.is_file() and (".bak" in p.name or ".backup" in p.name)

q_clean = query.strip()
for sfx in (".bak", ".backup"):
    if q_clean.endswith(sfx):
        q_clean = q_clean[: -len(sfx)]
        break

qpath = Path(q_clean).expanduser()
if is_backup_file(qpath):
    print(str(qpath.resolve()))
    raise SystemExit(0)

for candidate in (
    Path(query).expanduser(),
    bdir / query,
    bdir / q_clean,
    wroot / query,
    wroot / q_clean,
):
    if is_backup_file(candidate):
        print(str(candidate.resolve()))
        raise SystemExit(0)

cand_keys = {q_clean, Path(q_clean).name}
if not q_clean.startswith("/"):
    if q_clean in {
        ".zshrc", ".zshenv", ".zprofile", ".zlogin", ".zlogout",
        ".profile", ".bash_profile", ".bashrc", ".tmux.conf",
        ".inputrc", ".iterm2_shell_integration.zsh", ".gitconfig",
        ".gitignore_global", ".gitattributes", ".claude.json",
    }:
        cand_keys.add(q_clean)
    rel_clean = q_clean.lstrip("./")
    if rel_clean:
        flat_rel = rel_clean.replace("/", ".")
        cand_keys.add(flat_rel)
        cand_keys.add((f"wonderland{flat_rel}" if flat_rel.startswith(".") else f"wonderland.{flat_rel}"))
    for sub in ("cli", "shell", "notes"):
        sub_dir = bdir / sub
        if sub_dir.is_dir():
            for p in sub_dir.glob(f"{Path(q_clean).name}*"):
                if is_backup_file(p):
                    cand_keys.add(p.name)
else:
    try:
        rel = qpath.resolve().relative_to(wroot)
        flat = str(rel).replace("/", ".")
        cand_keys.add((f"wonderland{flat}" if flat.startswith(".") else f"wonderland.{flat}"))
    except ValueError:
        cand_keys.add(qpath.name)

matches = []
for p in bdir.rglob("*"):
    if not is_backup_file(p):
        continue
    name_l = p.name
    rel_bdir_l = str(p.relative_to(bdir))
    norm_name_l = name_l.lstrip(".")
    if any(k and (k in name_l or k in norm_name_l or k in rel_bdir_l) for k in cand_keys):
        matches.append((p.stat().st_mtime, p.resolve()))

if not matches:
    raise SystemExit(2)

matches.sort(key=lambda item: item[0], reverse=True)
if rank > len(matches):
    print(f"Only {len(matches)} backup(s) found for '{query}'.", file=sys.stderr)
    raise SystemExit(3)

print(str(matches[rank - 1][1]))
PY_FIND
)"
  local find_rc=$?
  if [[ $find_rc -eq 2 ]]; then
    print -u2 -- "wrestore: no .bak/.backup file matching '$query' found in $bdir"
    return 1
  elif [[ $find_rc -ne 0 || -z "$resolved_bak" ]]; then
    return 1
  fi

  local dest_path
  if [[ -n "$explicit_dest" ]]; then
    local d_clean="$explicit_dest"
    [[ "$d_clean" == "~/"* ]] && d_clean="$HOME/${d_clean#~/}"
    dest_path="${d_clean:A}"
  else
    dest_path="$("$docs_py" - "$resolved_bak" "$wroot" << 'PY_DEST'
import re
import sys
from pathlib import Path

bak = Path(sys.argv[1])
wroot = Path(sys.argv[2]).resolve()
home = Path.home()

stem = re.sub(r"(\.[0-9]{8}[-_][0-9]{6})?(\.bak|\.backup).*$", "", bak.name)

if stem == "ssh.config":
    print(str(home / ".ssh" / "config"))
elif stem.startswith("config."):
    rest = stem[len("config."):]
    if rest == "starship.toml":
        print(str(home / ".config" / "starship.toml"))
    elif rest.startswith("git."):
        print(str(home / ".config" / "git" / rest[4:]))
    elif rest.startswith("gh."):
        print(str(home / ".config" / "gh" / rest[3:]))
    elif rest.startswith("buildkit."):
        print(str(home / ".config" / "buildkit" / rest[9:]))
    elif rest.startswith("containerd."):
        print(str(home / ".config" / "containerd" / rest[11:]))
    elif rest.startswith("containers."):
        print(str(home / ".config" / "containers" / rest[11:]))
    elif rest.startswith("micro."):
        print(str(home / ".config" / "micro" / rest[6:]))
    else:
        print(str(home / ".config" / rest.replace(".", "/")))
elif stem.lstrip(".").startswith("wonderland."):
    _s = stem.lstrip(".")
    rel_flat = _s[len("wonderland."):]
    known_prefixes = [
        ("vaults.daemonless-machine.reference-harness.crates.", wroot / "vaults/daemonless-machine/reference-harness/crates"),
        ("vaults.daemonless-machine.reference-harness.", wroot / "vaults/daemonless-machine/reference-harness"),
        ("vaults.daemonless-machine.", wroot / "vaults/daemonless-machine"),
        ("wonderland.forge.images.wonderland-slim.", wroot / "wonderland/forge/images/wonderland-slim"),
        ("images.debian-golden.", wroot / "images/debian-golden"),
        ("cli.", wroot / "cli"),
    ]
    for pref, base in known_prefixes:
        if rel_flat.startswith(pref):
            print(str(base / rel_flat[len(pref):]))
            raise SystemExit(0)
    decoded_rel = rel_flat.replace("..", "/.")
    print(str(wroot / decoded_rel))
elif stem.lstrip(".").startswith("wonderland"):
    _s = stem.lstrip(".")
    tail = _s[len("wonderland"):]
    if tail.startswith(".."):
        print(str(wroot / tail[1:]))
    elif tail.startswith("."):
        print(str(wroot / tail[1:]))
    else:
        print(str(wroot / tail))
elif stem in {"Makefile", "Cargo.toml", "pyproject.toml", "ruff.toml", "requirements.txt"}:
    print(str(wroot / stem))
else:
    print(str(home / stem))
PY_DEST
)"
  fi

  local _bak_ts_raw="${resolved_bak##*.}"
  _bak_ts_raw="${_bak_ts_raw%.bak}"
  _bak_ts_raw="${_bak_ts_raw%.backup}"
  if [[ "$_bak_ts_raw" == [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9] ]]; then
    local _ymd="${_bak_ts_raw%%-*}"
    local _hms="${_bak_ts_raw##*-}"
    local _pretty_ts="${_ymd[1,4]}-${_ymd[5,6]}-${_ymd[7,8]} ${_hms[1,2]}:${_hms[3,4]}:${_hms[5,6]}"
    print -r -- "Backup : $resolved_bak ($_pretty_ts)"
  else
    print -r -- "Backup : $resolved_bak"
  fi
  _wassert_exact_case "$dest_path" || return 2
  print -r -- "Target : $dest_path"
  print -n -- "Restore over target without auto-backup? [y/N] "
  local reply
  read -r reply
  case "$reply" in
    [yY]|[yY][eE][sS]) ;;
    *)
      print -r -- "Restore cancelled."
      return 1
      ;;
  esac

  mkdir -p "${dest_path:h}"
  cp -p "$resolved_bak" "$dest_path" || return 1
  print -r -- "Restored '$resolved_bak' -> '$dest_path'"
}

# Backwards-compatible alias for former standalone wbackups
alias wbackups='wbackup ls'
