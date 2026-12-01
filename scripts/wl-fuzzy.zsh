#!/usr/bin/env zsh
set -euo pipefail

_wl_fuzzy_synonyms() {
  local slug="$1"
  case "$slug" in
    welcome)       print -r -- "mount vault open sparsebundle WonderlandShared start session" ;;
    rest)          print -r -- "unmount eject close vault stop session sleep" ;;
    flow)          print -r -- "sync backup weave preserve mount vault full pipeline" ;;
    weave)         print -r -- "build bundle hash sha256 artifacts writings" ;;
    preserve)      print -r -- "mirror external drive ssd backup copy docs sha256" ;;
    note)          print -r -- "journal write note search notes todo micro" ;;
    doc)           print -r -- "docs documentation markdown guide manual edit" ;;
    index)         print -r -- "rebuild index catalog docs list" ;;
    find)          print -r -- "search text keyword grep ripgrep look up" ;;
    golden)        print -r -- "image test pytest rootfs serial manifest baseline" ;;
    podman)        print -r -- "container vm machine image build ps start status" ;;
    registry)      print -r -- "manifest ledger artifacts json markdown" ;;
    apps)          print -r -- "app server port start open smoke test build clean bak" ;;
    spark*)        print -r -- "compute run task burst parallel session debian slim" ;;
    crystal*)      print -r -- "memory snapshot history ledger proven artifact gem seed amber vein" ;;
    veil*)         print -r -- "privacy boundary isolate screen sight cloak" ;;
    mesh*)         print -r -- "connect host drive sync bridge relay node" ;;
    lens*)         print -r -- "shape split route focus flow" ;;
    optics*)       print -r -- "inspect status health trace proof recall find" ;;
    craft*)        print -r -- "clean delete bak verify check rest keep" ;;
  esac
}

wl_fuzzy() {
  local dry_run=0
  local query=""
  local line slug cmd desc syns rows selected

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --dry-run)
        dry_run=1
        shift
        ;;
      *)
        query="${query:+$query }$1"
        shift
        ;;
    esac
  done

  if [[ ! -x /opt/homebrew/bin/fzf ]]; then
    print -u2 "error: /opt/homebrew/bin/fzf not found"
    return 127
  fi

  rows=""
  while IFS= read -r line; do
    # Match lines like: "  flow               [wl flow [--dry-run] [--eject]] -> Run ..."
    if [[ "$line" =~ '^[[:space:]]*([a-z0-9-]+)[[:space:]]*\[([^\]]+)\][[:space:]]*->[[:space:]]*(.+)$' ]]; then
      slug="${match[1]}"
      cmd="${match[2]%% *}"
      desc="${match[3]}"
      syns="$(_wl_fuzzy_synonyms "$slug")"
      rows+="${slug}"$'\t'"${cmd}"$'\t'"${desc}"$'\t'"${syns}"$'\n'
    fi
  done < <(wcmd)

  if [[ -z "$rows" ]]; then
    print -u2 "error: no entries parsed from wcmd"
    return 1
  fi

  selected="$(
    printf '%s' "$rows" \
      | /opt/homebrew/bin/fzf \
          --delimiter=$'\t' \
          --with-nth=1,3 \
          --query="$query" \
          --prompt="wl> " \
          --preview 'printf "Slug: %s\nBase Command: %s\nDetails: %s\n\nHelp:\n" {1} {2} {3}; {2} --help 2>/dev/null || true' \
          --preview-window='right:55%:wrap'
  )" || return 130

  cmd="$(print -r -- "$selected" | awk -F'\t' '{print $2}')"
  if [[ -z "$cmd" ]]; then
    print -u2 "error: could not extract command from selection"
    return 1
  fi

  if [[ "$dry_run" -eq 1 ]]; then
    print -r -- "[dry-run] $cmd"
    return 0
  fi

  # For mutating routes, run --dry-run first when supported before executing.
  case "$cmd" in
    "wl flow"|"wl preserve"|"wl weave"|"wl podman"|"wl apps")
      print -u2 "checking --dry-run for: $cmd"
      eval "$cmd --dry-run" 2>/dev/null || true
      ;;
  esac

  print -u2 "running: $cmd"
  eval "$cmd"
}
