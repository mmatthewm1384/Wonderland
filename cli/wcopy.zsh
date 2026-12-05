#!/usr/bin/env zsh
# Wonderland Clipboard & Canonical Header Module (cli/wcopy.zsh)
# Provides: wcopy, _wcopy completion

wcopy() {
  local -a target_files=()
  local line_range=""
  local tmp_file=""

  if [[ ! -t 0 ]]; then
    local stdin_body
    stdin_body="$(cat)"
    tmp_file="$(mktemp /tmp/wcopy.stdin.XXXXXX)"
    {
      print -r -- "stdin  <pipe>"
      print -r -- "---"
      printf '%s\n' "$stdin_body"
    } > "$tmp_file"
    cat "$tmp_file" | pbcopy
    print -r -- "[wcopy] Copied stdin to clipboard and wrote ${tmp_file}."
    return 0
  fi

  if [[ $# -eq 0 ]]; then
    print -u2 -- "[wcopy] Error: No input file specified."
    return 1
  fi

  local -a args=("$@")
  local -i idx=1
  while (( idx <= ${#args[@]} )); do
    local arg="${args[$idx]}"
    if [[ "$arg" =~ ^[0-9]+:[0-9]*$ ]] || [[ "$arg" =~ ^:[0-9]+$ ]]; then
      line_range="$arg"
    elif [[ "$arg" =~ ^[0-9]+$ ]] && (( idx + 1 <= ${#args[@]} )) && [[ "${args[$((idx + 1))]}" =~ ^[0-9]+$ ]]; then
      line_range="${arg}:${args[$((idx + 1))]}"
      idx=$((idx + 1))
    else
      local resolved=""
      local cand
      for cand in \
        "$PWD/$arg" \
        "$arg" \
        "${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}/$arg" \
        "${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}/.backups/$arg"
      do
        if [[ -f "$cand" ]]; then
          resolved="$cand"
          break
        fi
      done

      if [[ -n "$resolved" ]]; then
        target_files+=("$resolved")
      else
        print -u2 -- "[wcopy] Warning: File not found: $arg"
      fi
    fi
    idx=$((idx + 1))
  done

  if (( ${#target_files[@]} == 0 )); then
    print -u2 -- "[wcopy] Error: Valid files could not be resolved."
    return 1
  fi

  if [[ -n "$line_range" && ${#target_files[@]} -gt 1 ]]; then
    print -u2 -- "[wcopy] Error: Line range ($line_range) can only be applied to a single file."
    return 1
  fi

  local out=""
  local sep=$'\n---\n'
  local block_sep=$'\n\n'
  local fp
  for fp in "${target_files[@]}"; do
    local fn cp body s e
    fn=$(basename "$fp")
    cp=$(realpath "$fp")
    if [[ -n "$line_range" ]]; then
      s="${line_range%%:*}"
      e="${line_range##*:}"
      [[ -z "$s" ]] && s=1
      if [[ -z "$e" ]]; then
        body=$(sed -n "${s},\$p" "$cp")
      else
        body=$(sed -n "${s},${e}p" "$cp")
      fi
    else
      body=$(cat "$cp")
    fi

    [[ -n "$out" ]] && out+="$block_sep"
    out+="${fn}  ${cp}${sep}${body}"
  done

  local cleaned
  cleaned="$(printf '%s' "$out" | perl -0777 -pe 's/\n+\z//')"

  if (( ${#target_files[@]} == 1 )); then
    tmp_file="/tmp/wcopy.$(basename "${target_files[1]}")"
  else
    tmp_file="$(mktemp /tmp/wcopy.multi.XXXXXX)"
  fi

  printf '%s\n' "$cleaned" > "$tmp_file"
  cat "$tmp_file" | pbcopy
  print -r -- "[wcopy] Copied ${#target_files[@]} file(s) with canonical headers to clipboard and wrote ${tmp_file}."
  return 0
}

_wcopy() {
  local -a template_files
  local -a line_templates=('1:' '1:50' '1:100' '50:' '100:')
  local expl

  template_files=(${(@f)"$(find . -maxdepth 3 -type f \
    ! -path "*/.*" \
    ! -path "*/node_modules/*" \
    ! -path "*/target/*" \
    ! -name "*.png" \
    ! -name "*.jpg" \
    ! -name "*.pyc" \
    ! -name "*.zip" 2>/dev/null)"})

  _arguments -s -S "*:file or range:->args"
  case "$state" in
    args)
      _wanted files expl "Clean Text Candidates" _multi_parts / template_files
      _wanted lines expl "Line Range Templates" compadd -a line_templates
      ;;
  esac
}

if whence -w compdef >/dev/null 2>&1; then
  compdef _wcopy wcopy
fi
