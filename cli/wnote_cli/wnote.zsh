# Wonderland Notes (wnote) — modular CLI workflow
# Backed by wnote_lib.py in the same directory

_WNOTE_CLI_DIR="${${(%):-%x}:A:h}"

wnote() {
  local notes_dir="$WONDERLAND_ROOT/notes"
  mkdir -p "$notes_dir"

  local py_bin="${WONDERLAND_ROOT:-$HOME/wonderland}/.venv-docs/bin/python"
  [[ -x "$py_bin" ]] || py_bin="python3"
  local wnote_lib="$_WNOTE_CLI_DIR/wnote_lib.py"

  local -a note_editor
  if [[ "${EDITOR:-micro}" == "micro" ]]; then
    note_editor=(micro -ruler false)
  else
    note_editor=(${=EDITOR})
  fi

  local day_stamp
  day_stamp=$(date "+%Y-%m-%d")
  local daily_file="$notes_dir/${day_stamp}-evergreen.md"

  "$py_bin" "$wnote_lib" prune "$notes_dir" "$daily_file" "${1:-}"

  case "${1:-}" in
    list|read)
      if (( $+commands[fzf] )); then
        local -a filter_queries filter_labels
        filter_queries=("" "this-week " "1w-ago " "2w-ago " "3w-ago " "4w-ago ")
        filter_labels=("All Notes" "This Week" "~1 Week Ago" "~2 Weeks Ago" "~3 Weeks Ago" "~4 Weeks Ago")
        local f_idx=1
        local cur_query=""

        while true; do
          local fzf_out
          fzf_out=$(mktemp "${TMPDIR:-/tmp}/wnote_fzf_out.XXXXXX")
          local -a fzf_opts
          fzf_opts=(
            --prompt="Notes [${filter_labels[$f_idx]}] > "
            --header="Ctrl-G: cycle weeks/all  |  Type month/date/word  |  Enter: edit in micro  |  Ctrl-D: del  |  Ctrl-Q: quit"
            --expect=ctrl-g,ctrl-d,ctrl-q
            --height=60%
            --reverse
            --delimiter=$'\t'
            --with-nth=2
            --query "$cur_query"
          )

          "$py_bin" "$wnote_lib" stream "$notes_dir" | fzf "${fzf_opts[@]}" > "$fzf_out"
          local fzf_rc=$?

          if [[ "$fzf_rc" -eq 130 ]]; then
            rm -f "$fzf_out"
            if [[ -n "$cur_query" || "$f_idx" -ne 1 ]]; then
              f_idx=1
              cur_query=""
              continue
            fi
            return 0
          fi

          local key picked
          key=$("$py_bin" -c 'import sys; lines=open(sys.argv[1]).read().splitlines(); print(lines[0] if lines else "")' "$fzf_out")
          picked=$("$py_bin" -c 'import sys; lines=open(sys.argv[1]).read().splitlines(); print(lines[1] if len(lines)>1 else "")' "$fzf_out")
          rm -f "$fzf_out"

          [[ "$key" == "ctrl-q" ]] && return 0

          if [[ "$key" == "ctrl-g" ]]; then
            f_idx=$(( (f_idx % ${#filter_queries[@]}) + 1 ))
            cur_query="${filter_queries[$f_idx]}"
            continue
          fi

          if [[ -z "$picked" ]]; then
            if [[ -n "$cur_query" || "$f_idx" -ne 1 ]]; then
              f_idx=1
              cur_query=""
              continue
            fi
            return 0
          fi

          local target_loc="${picked%%$'\t'*}"
          local target_file="${target_loc%:*}"
          local target_line="${target_loc##*:}"
          local display_text="${picked#*$'\t'}"

          if [[ "$key" == "ctrl-d" ]]; then
            print -r -- ""
            print -r -- "Selected: $display_text"
            local confirm
            read -r "confirm?Delete this entry? [y/N]: "
            if [[ "$confirm" == [yY] ]]; then
              "$py_bin" "$wnote_lib" delete "$target_file" "$target_line"
              print -r -- "Removed entry from ${target_file:t}"
            else
              print -r -- "Cancelled — entry kept."
            fi
            continue
          fi

          # Enter: open selected entry directly in micro via temp file; save moves/re-timestamps to today
          local edit_tmp
          edit_tmp=$(mktemp "${TMPDIR:-/tmp}/wnote_edit.XXXXXX.md") || continue
          "$py_bin" "$wnote_lib" extract "$target_file" "$target_line" "$edit_tmp"
          "${note_editor[@]}" "$edit_tmp"

          if [[ -s "$edit_tmp" ]]; then
            local new_ts cur_day cur_daily
            new_ts=$(date "+%m/%d %H:%M")
            cur_day=$(date "+%Y-%m-%d")
            cur_daily="$notes_dir/${cur_day}-evergreen.md"
            if [[ ! -f "$cur_daily" ]]; then
              print -r -- "# Wonderland Notes — $cur_day" > "$cur_daily"
              print -r -- "" >> "$cur_daily"
            fi
            "$py_bin" "$wnote_lib" move_edit "$target_file" "$target_line" "$edit_tmp" "$cur_daily" "$new_ts"
            print -r -- "Moved updated entry to ${cur_daily:t} ($new_ts)"
          else
            print -r -- "Edit empty — original entry kept."
          fi
          rm -f "$edit_tmp"
          continue
        done
      else
        cat "$notes_dir"/*.md 2>/dev/null | ${=PAGER:-less -R}
        return $?
      fi
      ;;
    find)
      shift
      local kw="${1:-}"
      if [[ -z "$kw" ]]; then
        wnote list
        return $?
      fi
      if (( $+commands[rg] )); then
        rg -n --color=auto "$kw" "$notes_dir" 2>/dev/null
      else
        grep -rn "$kw" "$notes_dir" 2>/dev/null
      fi
      return $?
      ;;
  esac

  if [[ ! -f "$daily_file" ]]; then
    print -r -- "# Wonderland Notes — $day_stamp" > "$daily_file"
    print -r -- "" >> "$daily_file"
  fi

  if [[ $# -gt 0 ]]; then
    print -r -- "- $(date "+%m/%d %H:%M") — $*" >> "$daily_file"
    print -r -- "Captured to $daily_file"
    return 0
  fi

  local tmp_file
  tmp_file=$(mktemp "${TMPDIR:-/tmp}/wnote.XXXXXX.md") || return 1
  "${note_editor[@]}" "$tmp_file"

  if [[ -s "$tmp_file" ]]; then
    local ts saved
    ts=$(date "+%m/%d %H:%M")
    saved=$("$py_bin" "$wnote_lib" append "$tmp_file" "$daily_file" "$ts")
    if [[ "$saved" == "1" ]]; then
      print -r -- "Saved entry to $daily_file"
    else
      print -r -- "Empty note discarded."
    fi
  else
    print -r -- "Empty note discarded."
  fi

  rm -f "$tmp_file"
}

_wnote_complete() {
  if (( CURRENT == 2 )); then
    _values 'wn actions' \
      'list[Browse entries (Enter: edit in micro | Ctrl-D: del | Ctrl-G: weeks)]' \
      'read[Browse entries (Enter: edit in micro | Ctrl-D: del | Ctrl-G: weeks)]' \
      'find[Search entries by keyword or open list]'
    _message 'or type note text / leave empty to open micro'
  elif [[ "${words[2]}" == "find" ]]; then
    _message 'search keyword'
  fi
}

alias wn='wnote'
if (( $+functions[compdef] )); then
  compdef _wnote_complete wnote wn
fi
