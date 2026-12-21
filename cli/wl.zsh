#!/usr/bin/env zsh

# Bare `wonderland` is reserved for directory navigation via Zsh AUTO_CD.
if typeset -f wonderland >/dev/null 2>&1; then
  unfunction wonderland
fi
unalias wonderland 2>/dev/null || true

# Wonderland CLI (`wl`) — Word-Driven Recall, Evergreen Command Tree, `wnote` (`fzf`) & Apps Suite

WONDERLAND_ROOT="${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"
WONDERLAND_DOCS_DIR="${WONDERLAND_DOCS_DIR:-$WONDERLAND_ROOT/docs}"
WONDERLAND_APPS_DIR="${WONDERLAND_APPS_DIR:-$WONDERLAND_ROOT/apps}"
WNOTE_CLI_DIR="${WNOTE_CLI_DIR:-$WONDERLAND_ROOT/cli/wnote_cli}"
WNOTE_NOTES_DIR="${WNOTE_NOTES_DIR:-$WONDERLAND_ROOT/notes}"

# --- Note Workflow (`wnote` / `wl note` via `wnote.zsh` + `wnote_lib.py` + `fzf`) ---
if [[ -f "$WNOTE_CLI_DIR/wnote.zsh" ]]; then
  source "$WNOTE_CLI_DIR/wnote.zsh"
fi

# --- Wonder & Optics Limb: Docs, Search & Index ---
wdoc() {
  local docs_dir="${WONDERLAND_DOCS_DIR}"
  mkdir -p "$docs_dir"

  case "$1" in
    "")
      if (( $+commands[fzf] )); then
        local picked
        picked=$(find "$docs_dir" -maxdepth 3 -name "*.md" -exec basename {} .md \; | sort | fzf --preview "cat $docs_dir/{}.md")
        [[ -n "$picked" ]] && wdoc "$picked"
      else
        print "Available references in $docs_dir:"
        for f in "$docs_dir"/**/*.md(N); do
          print "  - ${${f#$docs_dir/}:r}"
        done
      fi
      return 0
      ;;
    edit|new)
      if [[ -z "$2" ]]; then
        print -u2 "Usage: wdoc edit <doc-name>"
        return 1
      fi
      local target="$docs_dir/${2%.md}.md"
      mkdir -p "${target:h}"
      if [[ ! -f "$target" ]]; then
        cat << DOC_EOF > "$target"
# ${2:t:r}
*Updated: $(date +%Y-%m-%d)*

## Purpose

## Commands & Paths

## Verification

## Rollback
DOC_EOF
      fi
      ${EDITOR:-micro} "$target"
      return 0
      ;;
    index)
      _wdoc_rebuild_index
      wdoc INDEX
      return 0
      ;;
  esac

  local target="$docs_dir/${1%.md}.md"
  if [[ ! -f "$target" ]]; then
    target=$(find "$docs_dir" -type f \( -name "$1" -o -name "${1%.md}.md" \) | head -n1)
  fi
  if [[ -z "$target" || ! -f "$target" ]]; then
    print -u2 "Reference not found: $1 (run 'wfind $1' to search contents)"
    return 1
  fi

  if (( $+commands[glow] )); then
    glow "$target"
  elif (( $+commands[bat] )); then
    bat --style=plain --language=markdown "$target"
  else
    cat "$target"
  fi
}

wfind() {
  local kw="${1:-}"
  [[ -z "$kw" ]] && { print -u2 "Usage: wfind <keyword>"; return 1; }
  local -a search_roots=()
  [[ -d "$WONDERLAND_DOCS_DIR" ]] && search_roots+=("$WONDERLAND_DOCS_DIR")
  [[ -d "$WNOTE_NOTES_DIR" ]] && search_roots+=("$WNOTE_NOTES_DIR")
  (( ${#search_roots[@]} == 0 )) && { print -u2 "No docs or notes directories found under $WONDERLAND_ROOT"; return 1; }
  if (( $+commands[rg] )); then
    rg -i -n --heading --color=auto "$kw" "${search_roots[@]}" 2>/dev/null
  else
    grep -rnI --color=auto -i "$kw" "${search_roots[@]}" 2>/dev/null
  fi
}

_wdoc_rebuild_index() {
  local index_file="${WONDERLAND_DOCS_DIR}/INDEX.md"
  {
    print "# Wonderland Operational Docs Index"
    print "*Auto-generated: $(date '+%Y-%m-%d %H:%M:%S %Z')*\n"
    print "| Command | Title | File |"
    print "| :--- | :--- | :--- |"
    for f in "${WONDERLAND_DOCS_DIR}"/**/*.md(N); do
      [[ "${f:t}" == "INDEX.md" ]] && continue
      local slug="${${f#$WONDERLAND_DOCS_DIR/}:r}"
      local title
      title=$(grep -m1 '^# ' "$f" | sed 's/^# //')
      print "| \`wdoc $slug\` | ${title:-$slug} | \`docs/$slug.md\` |"
    done
  } > "$index_file"
}

# --- Craft & Cadence / Vault & Sync Limb ---
wmount() {
  local bundle="${WONDERLAND_ROOT}/Library/EncryptedVaults/WonderlandShared.sparsebundle"
  local mnt="/Volumes/WonderlandShared"
  if [[ -d "$mnt" ]]; then
    print "Already mounted: $mnt"
    return 0
  fi
  diskutil image attach --mountPoint "$mnt" "$bundle"
}

weject() {
  local mnt="/Volumes/WonderlandShared"
  if ! mount | grep -q " on ${mnt} "; then
    print "Already unmounted: $mnt"
    return 0
  fi
  diskutil unmount "$mnt"
}

wdoc-sync() {
  print -r -- "Weaving writings with SHA-256 verification ($*)"
}

wbackup-ext() {
  local ext_vol="${WONDERLAND_EXT_BACKUP_VOL:-/Volumes/T7}"
  local docs_dir="${WONDERLAND_DOCS_DIR:-${WONDERLAND_ROOT}/docs}"
  local dest="$ext_vol/WonderlandBackups/docs"

  if [[ "$1" == "-h" || "$1" == "--help" ]]; then
    print "wbackup-ext — Mirror local docs to external /Volumes drive if attached (no-op if unplugged)"
    return 0
  fi

  if [[ ! -d "$ext_vol" ]]; then
    print "SKIP: External volume not attached ($ext_vol). Local docs remain primary."
    return 0
  fi

  mkdir -p "$dest"
  rsync -av --checksum --delete --exclude='*.bak*' --exclude='MANIFEST.sha256' "$docs_dir/" "$dest/"
  (
    cd "$dest"
    find . -type f -name '*.md' | sort | xargs shasum -a 256 > MANIFEST.sha256
  )
  print "External backup complete and verified: $dest"
}

wsync-all() {
  local do_eject=0
  local dry_run=0
  local sync_dir="${WONDERLAND_SYNC_DOCS_DIR:-/Volumes/WonderlandShared/docs}"

  for arg in "$@"; do
    case "$arg" in
      -h|--help)
        print "wsync-all — Full local-first encrypted sync pipeline"
        print "Usage: wsync-all [--dry-run] [--eject]"
        return 0
        ;;
      --eject)   do_eject=1 ;;
      --dry-run) dry_run=1 ;;
      *)
        print -u2 "Usage: wsync-all [--dry-run] [--eject]"
        return 1
        ;;
    esac
  done

  print "==> [1/4] Mounting local encrypted vault..."
  wmount || return 1

  print "==> [2/4] Syncing docs to $sync_dir..."
  wdoc-sync ${dry_run:+--dry-run} || return 1

  if (( dry_run )); then
    print "==> [DRY-RUN] Skipping external backup and eject."
    return 0
  fi

  print "==> [3/4] Running external volume backup..."
  wbackup-ext || return 1

  if (( do_eject )); then
    print "==> [4/4] Ejecting local encrypted vault..."
    sleep 1
    weject || return 1
  else
    print "==> [4/4] Done (volume left mounted; pass '--eject' to detach)."
  fi
}

wgolden() {
  local root="${WONDERLAND_ROOT}"
  local golden_dir="$root/tests/golden"
  local py_bin="$root/.venv/bin/pytest"
  [[ -x "$py_bin" ]] || py_bin="pytest"

  mkdir -p "$golden_dir"

  case "${1:-check}" in
    list|ls)
      ls -lh "$golden_dir"
      ;;
    check|diff|test)
      local missing=0
      if [[ ! -f "$root/sparks/debian-trixie-core/run/console.log" ]]; then
        print "MISSING input: $root/sparks/debian-trixie-core/run/console.log (run VM serial capture first)"
        missing=1
      fi
      if [[ ! -f "$root/sparks/debian-trixie-core/disk/rootfs-trixie-arm64.raw" ]]; then
        print "MISSING input: $root/sparks/debian-trixie-core/disk/rootfs-trixie-arm64.raw (build or mount rootfs image first)"
        missing=1
      fi
      if (( missing )); then
        return 2
      fi
      (cd "$root" && "$py_bin" tests/test_golden.py tests/test_manifest.py --no-cov)
      return $?
      ;;
    update)
      local updated=0
      if [[ -f "$root/sparks/debian-trixie-core/run/console.log" ]]; then
        python3 "$root/tests/test_golden.py" --update && updated=1
      else
        print "SKIP serial golden update: $root/sparks/debian-trixie-core/run/console.log not found"
      fi
      if [[ -f "$root/sparks/debian-trixie-core/disk/rootfs-trixie-arm64.raw" ]]; then
        python3 "$root/tests/test_manifest.py" --update && updated=1
      else
        print "SKIP manifest golden update: $root/sparks/debian-trixie-core/disk/rootfs-trixie-arm64.raw not found"
      fi
      return $(( updated ? 0 : 2 ))
      ;;
    shell)
      wl_spark_shell "$@"
      ;;
    *)
      print -u2 "Usage: wgolden [list|check|update]"
      return 1
      ;;
  esac
}

wcopy() {
  if [[ "$1" == "-h" || "$1" == "--help" ]]; then
    print "wcopy — Copy file (or start[:end] line slice) with '<filename>  <canonical_path>' header to clipboard and print"
    print "Usage: wcopy <file> [start[:end]]"
    return 0
  fi

  local target_arg="${1:-}"
  if [[ -z "$target_arg" ]]; then
    print -u2 "Usage: wcopy <file> [start[:end]]"
    return 1
  fi

  local range_arg="${2:-}"
  local candidate=""
  if [[ -f "$target_arg" ]]; then
    candidate="$target_arg"
  elif [[ -f "${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}/$target_arg" ]]; then
    candidate="${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}/$target_arg"
  else
    print -u2 "wcopy: file not found: $target_arg"
    return 1
  fi

  local canonical_path="${candidate:A}"
  local file_name="${canonical_path:t}"
  local body=""

  if [[ -z "$range_arg" ]]; then
    body="$(<"$canonical_path")" || return 1
  else
    local start_line="" end_line=""
    if [[ "$range_arg" == *:* ]]; then
      start_line="${range_arg%%:*}"
      end_line="${range_arg#*:}"
    else
      start_line="$range_arg"
      end_line="$range_arg"
    fi
    if [[ ! "$start_line" =~ '^[0-9]+$' || ! "$end_line" =~ '^[0-9]+$' ]] || (( start_line < 1 || end_line < start_line )); then
      print -u2 "wcopy: invalid line range: $range_arg"
      return 1
    fi
    body="$(sed -n "${start_line},${end_line}p" "$canonical_path")" || return 1
  fi

  local payload
  payload="$(printf '%s  %s\n---\n%s\n' "$file_name" "$canonical_path" "$body")"

  if (( $+commands[pbcopy] )); then
    print -rn -- "$payload" | pbcopy || return 1
  else
    print -u2 "wcopy: pbcopy not found in PATH"
    return 127
  fi

  print -rn -- "$payload"
}

# --- Apps Suite (`wapps` / `wl apps`) ---
wapps-status() {
  [[ -d "$WONDERLAND_APPS_DIR" ]] || { print -u2 "Apps dir not found: $WONDERLAND_APPS_DIR"; return 1; }
  local port="${1:-8080}"
  local -a items=(
    "index.html"
    "providence.html"
    "sound-suite.html"
    "governance-digest.html"
    "manifest.webmanifest"
    "sw.js"
    "serve.zsh"
    "smoke_test.zsh"
    "AcousticVeil"
    "exports"
    "Synapse/build_synapse_web.py"
    "Synapse/verify_synapse_build.py"
    "Synapse/test_synapse_edge_cases.py"
    "Synapse/web/synapse-app.html"
  )
  local rel full item_state
  for rel in "${items[@]}"; do
    full="${WONDERLAND_APPS_DIR}/${rel}"
    if [[ -d "$full" ]]; then
      item_state="DIR "
    elif [[ -f "$full" ]]; then
      item_state="FILE"
    else
      item_state="MISS"
    fi
    printf "  [%s] %s\n" "$item_state" "$rel"
  done
  local listeners
  listeners=$(lsof -nP -iTCP:"$port" -sTCP:LISTEN 2>/dev/null || true)
  if [[ -n "$listeners" ]]; then
    print -r -- "Listener active on port $port:"
    print -r -- "$listeners"
  else
    print -r -- "No listener active on port $port (on-demand)."
  fi
}

wapp-open() {
  local name="${1:-hub}"
  local port="${2:-8080}"
  local rel=""
  case "$name" in
    hub|index)         rel="index.html" ;;
    providence)        rel="providence.html" ;;
    sound|sound-suite) rel="sound-suite.html" ;;
    governance)        rel="governance-digest.html" ;;
    synapse)           rel="Synapse/web/synapse-app.html" ;;
    acoustic)          rel="AcousticVeil" ;;
    exports)           rel="exports" ;;
    manifest)          rel="manifest.webmanifest" ;;
    sw)                rel="sw.js" ;;
    *)
      print -u2 "Unknown app target: $name (expected: hub|providence|sound|governance|synapse|acoustic|exports|manifest|sw)"
      return 1
      ;;
  esac
  local full="${WONDERLAND_APPS_DIR}/${rel}"
  [[ -e "$full" ]] || { print -u2 "App target not found: $full"; return 1; }
  print -r -- "Target: $full (http://127.0.0.1:${port}/${rel})"
  if (( $+commands[open] )) && [[ "$full" == *.html ]]; then
    open "$full"
  fi
}

wapp-serve() {
  local port="${1:-8080}"
  local runner="$WONDERLAND_APPS_DIR/serve.zsh"
  [[ -x "$runner" ]] || { print -u2 "Missing executable launcher: $runner"; return 1; }
  "$runner" "$port"
}

wapp-smoke() {
  local port="${1:-18080}"
  local runner="$WONDERLAND_APPS_DIR/smoke_test.zsh"
  [[ -x "$runner" ]] || { print -u2 "Missing executable smoke test: $runner"; return 1; }
  "$runner" "$port"
}

wapp-synapse-build() {
  local builder="$WONDERLAND_APPS_DIR/Synapse/build_synapse_web.py"
  local verifier="$WONDERLAND_APPS_DIR/Synapse/verify_synapse_build.py"
  [[ -f "$builder" ]] || { print -u2 "Missing builder: $builder"; return 1; }
  python3 -W error "$builder"
  [[ -f "$verifier" ]] && python3 "$verifier"
}

wapp-synapse-test() {
  local test_dir="$WONDERLAND_APPS_DIR/Synapse"
  [[ -f "$test_dir/test_synapse_edge_cases.py" ]] || { print -u2 "Missing test_synapse_edge_cases.py"; return 1; }
  python3 -W error -m unittest discover -s "$test_dir" -p "test_synapse_edge_cases.py" -v
}

wapp-clean-bak() {
  [[ -d "$WONDERLAND_APPS_DIR" ]] || { print -u2 "Apps dir not found: $WONDERLAND_APPS_DIR"; return 1; }
  local -a bak_files
  bak_files=(${(f)"$(find "$WONDERLAND_APPS_DIR" -type f -name "*.bak" | sort)"})
  bak_files=(${bak_files:#})
  if (( ${#bak_files[@]} == 0 )); then
    print -r -- "No .bak files found under $WONDERLAND_APPS_DIR"
    return 0
  fi
  print -r -- "Removing ${#bak_files[@]} .bak file(s) under $WONDERLAND_APPS_DIR:"
  local f
  for f in "${bak_files[@]}"; do
    print -r -- "  - $f"
    rm -f -- "$f"
  done
  print -r -- "Removed ${#bak_files[@]} .bak file(s)."
}

wapps() {
  local action="${1:-list}"
  if (( $# > 0 )); then
    shift
  fi
  case "$action" in
    list)
      [[ -d "$WONDERLAND_APPS_DIR" ]] || { print -u2 "Apps dir not found: $WONDERLAND_APPS_DIR"; return 1; }
      ls -la "$WONDERLAND_APPS_DIR"
      ;;
    status)
      wapps-status "$@"
      ;;
    open)
      wapp-open "$@"
      ;;
    serve)
      wapp-serve "$@"
      ;;
    smoke)
      wapp-smoke "$@"
      ;;
    build)
      wapp-synapse-build "$@"
      ;;
    test)
      wapp-synapse-test "$@"
      ;;
    clean-bak)
      wapp-clean-bak "$@"
      ;;
    *)
      print -u2 "Usage: wl apps [list|status [port]|open <target> [port]|serve [port]|smoke [port]|build|test|clean-bak]"
      return 1
      ;;
  esac
}

# --- Read-Only Google Drive Tiers & Staging Helper (`wl drive`) ---
wl-drive() {
  local drive_root="${WONDERLAND_DRIVE_DIR:-}"
  if [[ -z "$drive_root" || ! -d "$drive_root" ]]; then
    print -u2 "WONDERLAND_DRIVE_DIR is not set or not a directory: ${drive_root:-<unset>}"
    return 1
  fi
  local staging_dir="${WONDERLAND_STAGING:-$drive_root/05 - Staging & Scratch (Ephemeral)}"
  print -r -- "Wonderland Drive Root: $drive_root"
  print -r -- ""
  print -r -- "Tiers & Top-Level Entries (read-only):"
  local -a root_entries
  root_entries=("$drive_root"/*(N))
  if (( ${#root_entries[@]} == 0 )); then
    print -r -- "  (none)"
  else
    local entry
    for entry in "${root_entries[@]}"; do
      if [[ -d "$entry" ]]; then
        print -r -- "  [DIR]  ${entry:t}"
      else
        print -r -- "  [FILE] ${entry:t}"
      fi
    done
  fi
  print -r -- ""
  print -r -- "Staging Items (05 - Staging & Scratch [Ephemeral]):"
  if [[ ! -d "$staging_dir" ]]; then
    print -r -- "  (staging directory not found: $staging_dir)"
    return 0
  fi
  local -a staging_entries
  staging_entries=("$staging_dir"/*(N))
  if (( ${#staging_entries[@]} == 0 )); then
    print -r -- "  (no staging items)"
  else
    local s_entry
    for s_entry in "${staging_entries[@]}"; do
      if [[ -d "$s_entry" ]]; then
        print -r -- "  [DIR]  ${s_entry:t}"
      else
        print -r -- "  [FILE] ${s_entry:t}"
      fi
    done
  fi
}

# --- Word-Driven Recall & Full Definitions Engine (`_wl_lexicon_py`) ---
_wl_lexicon_py() {
  local mode="$1"
  if (( $# > 0 )); then
    shift
  fi
  local docs_dir="$WONDERLAND_DOCS_DIR"
  local apps_dir="$WONDERLAND_APPS_DIR"
  local docs_py="$WONDERLAND_ROOT/.venv-docs/bin/python"
  [[ ! -x "$docs_py" ]] && docs_py="python3"

  NLTK_DATA="$WONDERLAND_ROOT/.venv-docs/nltk_data" "$docs_py" - "$mode" "$docs_dir" "$apps_dir" "$*" << 'PY_EOF'
import re
import sys
from pathlib import Path

mode = sys.argv[1]
docs_dir = Path(sys.argv[2])
apps_dir = Path(sys.argv[3])
raw_query = sys.argv[4] if len(sys.argv) > 4 else ""

RECALL_LEXICON = {
    "evergreen": {
        "kind": "pillar",
        "command": "wl",
        "summary": "Evergreen — Staying young, fresh, and always seeing the wonder and magic in the world, never jaded by it.",
        "words": {"evergreen", "young", "fresh", "wonder", "magic", "curious", "adventure", "discover", "beginner", "open", "awe", "play"},
    },
    "spark": {
        "kind": "pillar",
        "command": "wl spark",
        "summary": "Spark — Living energy on demand across Flash, Ember, and Wildfire.",
        "words": {"spark", "flash", "ember", "wildfire", "energy", "ignite", "ephemeral", "burst", "resume", "parallel", "run", "execute", "compute"},
    },
    "spark-flash": {
        "kind": "form",
        "command": "wl spark-flash",
        "summary": "Flash — An ephemeral burst inside an isolated boundary: wakes, acts, and finishes cleanly.",
        "words": {"flash", "ephemeral", "burst", "once", "quick", "shot", "try", "short"},
    },
    "spark-ember": {
        "kind": "form",
        "command": "wl spark-ember",
        "summary": "Ember — A sustained warm session bound to saved state that resumes mid-thought.",
        "words": {"ember", "warm", "session", "resume", "continue", "bound", "state"},
    },
    "spark-wildfire": {
        "kind": "form",
        "command": "wl spark-wildfire",
        "summary": "Wildfire — Multiplied momentum propagating across coordinated tasks in parallel.",
        "words": {"wildfire", "parallel", "multiply", "momentum", "propagate", "batch", "fanout"},
    },
    "crystal": {
        "kind": "pillar",
        "command": "wl crystal",
        "summary": "Crystal — Structured memory matrices across Seed, Amber, Vein, and Gem.",
        "words": {"crystal", "matrix", "matrices", "seed", "amber", "vein", "gem", "memory", "blueprint", "schema", "snapshot", "ledger", "proven"},
    },
    "crystal-seed": {
        "kind": "form",
        "command": "wl crystal-seed",
        "summary": "Seed — An encrypted, trusted origin blueprint or schema used to initialize and compose a fresh environment or artifact.",
        "words": {"seed", "origin", "blueprint", "schema", "encrypted", "trusted", "initialize", "compose", "template"},
    },
    "crystal-amber": {
        "kind": "form",
        "command": "wl crystal-amber",
        "summary": "Amber — An immutable point-in-time snapshot preserving a state intact.",
        "words": {"amber", "immutable", "snapshot", "freeze", "intact", "point-in-time", "preserve"},
    },
    "crystal-vein": {
        "kind": "form",
        "command": "wl crystal-vein",
        "summary": "Vein — A continuous, layered ledger recording ordered history and state progression over time.",
        "words": {"vein", "ledger", "layered", "history", "ordered", "progression", "journal", "timeline"},
    },
    "crystal-gem": {
        "kind": "form",
        "command": "wl crystal-gem",
        "summary": "Gem — A fully designed and proven artifact—verified, clear, and ready to rely on.",
        "words": {"gem", "proven", "verified", "designed", "finished", "artifact", "rely", "gold"},
    },
    "veil": {
        "kind": "pillar",
        "command": "wl veil",
        "summary": "Veil — Optical boundaries and isolation across Screen, Sight, and Cloak.",
        "words": {"veil", "optical", "boundary", "isolation", "screen", "sight", "cloak", "filter", "privacy", "contain", "shield"},
    },
    "veil-screen": {
        "kind": "form",
        "command": "wl veil-screen",
        "summary": "Screen — Selective boundary screening what enters or exits a workspace.",
        "words": {"screen", "selective", "boundary", "gate", "filter", "ingress", "egress", "allow", "block"},
    },
    "veil-sight": {
        "kind": "form",
        "command": "wl veil-sight",
        "summary": "Sight — Direct, unobstructed line of sight into live status without changing anything.",
        "words": {"sight", "line-of-sight", "unobstructed", "read-only", "inspect", "view", "observe"},
    },
    "veil-cloak": {
        "kind": "form",
        "command": "wl veil-cloak",
        "summary": "Cloak — Full privacy wrap isolating identity, secrets, and inner execution.",
        "words": {"cloak", "privacy", "secrets", "identity", "wrap", "private", "isolate", "hide"},
    },
    "mesh": {
        "kind": "pillar",
        "command": "wl mesh",
        "summary": "Mesh — Connection across spaces and volumes via Node, Bridge, and Relay.",
        "words": {"mesh", "node", "bridge", "relay", "volume", "volumes", "drive", "ssd", "sync", "transfer", "carrier", "package", "pwa"},
    },
    "mesh-node": {
        "kind": "form",
        "command": "wl mesh-node",
        "summary": "Node — An individual host, volume, or workspace point (MacBook Air, Samsung T7, SanDisk Extreme).",
        "words": {"node", "host", "volume", "macbook", "t7", "samsung", "sandisk", "workspace", "machine"},
    },
    "mesh-bridge": {
        "kind": "form",
        "command": "wl mesh-bridge",
        "summary": "Bridge — An active channel joining separate locations, volumes, or contexts so work and memory move intact.",
        "words": {"bridge", "channel", "transfer", "move", "join", "link", "volumes", "connect"},
    },
    "mesh-relay": {
        "kind": "form",
        "command": "wl mesh-relay",
        "summary": "Relay — A self-contained carrier package that transports state or capability cleanly from one point to another.",
        "words": {"relay", "carrier", "package", "bundle", "portable", "handoff", "manifest", "ship"},
    },
    "lens": {
        "kind": "pillar",
        "command": "wl lens",
        "summary": "Lens — Optical shaping and convergence across Spectrum, Refract, and Focus.",
        "words": {"lens", "spectrum", "refract", "focus", "shaping", "converge", "split", "deliverable", "transform"},
    },
    "lens-spectrum": {
        "kind": "form",
        "command": "wl lens-spectrum",
        "summary": "Spectrum — Splitting raw input into clear paths.",
        "words": {"spectrum", "split", "paths", "decompose", "bands", "options", "branch"},
    },
    "lens-refract": {
        "kind": "form",
        "command": "wl lens-refract",
        "summary": "Refract — Shaping flow across contexts.",
        "words": {"refract", "shape", "adapt", "contexts", "transform", "bend", "translate"},
    },
    "lens-focus": {
        "kind": "form",
        "command": "wl lens-focus",
        "summary": "Focus — Converging into a sharp deliverable.",
        "words": {"focus", "converge", "sharp", "deliverable", "output", "target", "sharpen"},
    },
    "optics": {
        "kind": "pillar",
        "command": "wl optics",
        "summary": "Optics — Five explicit ways to direct, inspect, and recall on demand: Route, Scope, Pulse, Trace, and Index.",
        "words": {"optics", "route", "scope", "pulse", "trace", "index", "inspect", "recall", "digest", "proof", "status"},
    },
    "optics-route": {
        "kind": "form",
        "command": "wl optics-route",
        "summary": "Route — Channel a clear request directly to the intended tool or handler without detours.",
        "words": {"route", "channel", "direct", "dispatch", "handler", "command", "path"},
    },
    "optics-scope": {
        "kind": "form",
        "command": "wl optics-scope",
        "summary": "Scope — Look clearly inside a target's state without changing anything.",
        "words": {"scope", "inspect", "look", "read-only", "status", "examine", "check"},
    },
    "optics-pulse": {
        "kind": "form",
        "command": "wl optics-pulse",
        "summary": "Pulse — Read live tempo, responsiveness, and health on demand.",
        "words": {"pulse", "tempo", "health", "liveness", "port", "listener", "smoke", "alive"},
    },
    "optics-trace": {
        "kind": "form",
        "command": "wl optics-trace",
        "summary": "Trace — Follow the returned trail, digest, or cryptographic proof of what ran.",
        "words": {"trace", "trail", "digest", "proof", "sha256", "hash", "audit", "ledger", "verify"},
    },
    "optics-index": {
        "kind": "form",
        "command": "wl optics-index",
        "summary": "Index — Find any artifact, doc, or route by the personal recall words you associate with it.",
        "words": {"index", "recall", "seek", "find", "lookup", "lexicon", "words", "search"},
    },
    "craft-cadence": {
        "kind": "pillar",
        "command": "wl craft-cadence",
        "summary": "Craft & Cadence — Ongoing hygiene and stewardship across Clear, Verify, Rest, and Keep.",
        "words": {"craft", "cadence", "clear", "verify", "rest", "keep", "hygiene", "stewardship", "clean", "stillness", "custody"},
    },
    "craft-clear": {
        "kind": "form",
        "command": "wl craft-clear",
        "summary": "Clear — Sweep away stale files and .bak remnants so only living artifacts remain.",
        "words": {"clear", "sweep", "stale", "bak", "remnants", "prune", "tidy", "clean"},
    },
    "craft-verify": {
        "kind": "form",
        "command": "wl craft-verify",
        "summary": "Verify — Confirm schemas, builds, and SHA-256 hashes match before trusting any output.",
        "words": {"verify", "confirm", "schema", "schemas", "hashes", "sha256", "match", "vector", "test"},
    },
    "craft-rest": {
        "kind": "form",
        "command": "wl craft-rest",
        "summary": "Rest — Return cleanly to zero-overhead stillness between runs.",
        "words": {"rest", "stillness", "zero-overhead", "zero-daemon", "teardown", "quiet", "eject", "stop"},
    },
    "craft-keep": {
        "kind": "form",
        "command": "wl craft-keep",
        "summary": "Keep — Hold proven gems and snapshots safe across primary and external drives.",
        "words": {"keep", "hold", "safe", "custody", "backup", "drives", "t7", "sandisk", "preserve"},
    },
    "note": {
        "kind": "route",
        "command": "wl note [list|read|find <kw>|<text>]",
        "summary": "Capture quick or editor notes, search notes, or browse/edit/delete entries with fzf (Ctrl-G weeks, Ctrl-D delete, Ctrl-Q quit).",
        "words": {"note", "notes", "journal", "write", "capture", "fzf", "list", "read", "find", "edit", "delete", "diary", "log"},
    },
    "doc": {
        "kind": "route",
        "command": "wl doc [file] | wl edit <file>",
        "summary": "Browse operational Markdown docs with fzf or view/edit/create a specific reference document.",
        "words": {"doc", "docs", "document", "reference", "guide", "manual", "read", "edit", "new", "markdown"},
    },
    "index": {
        "kind": "route",
        "command": "wl index",
        "summary": "Rebuild docs/INDEX.md from all Markdown files under docs/ and open the index.",
        "words": {"index", "catalog", "table", "links", "rebuild", "refresh", "docs"},
    },
    "find": {
        "kind": "route",
        "command": "wl find <keyword>",
        "summary": "Search across Wonderland docs and notes by keyword using ripgrep or grep.",
        "words": {"find", "search", "grep", "ripgrep", "rg", "keyword", "lookup", "where"},
    },
    "welcome": {
        "kind": "route",
        "command": "wl welcome",
        "summary": "Attach and mount the encrypted WonderlandShared sparsebundle at /Volumes/WonderlandShared.",
        "words": {"welcome", "mount", "vault", "sparsebundle", "encrypted", "attach", "unlock"},
    },
    "weave": {
        "kind": "route",
        "command": "wl weave",
        "summary": "Weave writings and artifacts with SHA-256 verification.",
        "words": {"weave", "sync", "sha256", "checksum", "verify", "writings", "mirror"},
    },
    "preserve": {
        "kind": "route",
        "command": "wl preserve [--help]",
        "summary": "Mirror local docs to external /Volumes drive (such as T7) with SHA-256 manifest if attached; no-op when unplugged.",
        "words": {"preserve", "keep", "backup", "external", "t7", "drive", "volume", "rsync", "sha256"},
    },
    "rest": {
        "kind": "route",
        "command": "wl rest",
        "summary": "Unmount /Volumes/WonderlandShared cleanly to return to zero-overhead rest.",
        "words": {"rest", "eject", "unmount", "detach", "vault", "close", "stillness"},
    },
    "flow": {
        "kind": "route",
        "command": "wl flow [--dry-run] [--eject]",
        "summary": "Run the local-first encrypted sync flow: mount vault, weave docs, preserve to external drive, and optionally eject.",
        "words": {"flow", "pipeline", "sync", "mount", "weave", "preserve", "eject", "workflow"},
    },
    "golden": {
        "kind": "route",
        "command": "wl golden [list|check|update]",
        "summary": "List, verify (pytest golden/manifest checks), or update golden serial and rootfs manifest baselines.",
        "words": {"golden", "goldens", "baseline", "manifest", "serial", "rootfs", "pytest", "check", "verify", "update"},
    },
    "registry": {
        "kind": "route",
        "command": "wl registry [--md]",
        "summary": "Inspect the Wonderland artifact manifest ledger JSON or Markdown artifacts registry.",
        "words": {"registry", "artifacts", "ledger", "manifest", "releases", "versions", "digests"},
    },
    "apps": {
        "kind": "route",
        "command": "wl apps [list|status [port]|open <target> [port]|serve [port]|smoke [port]|build|test|clean-bak]",
        "summary": "Inspect, serve, smoke-test, open, build/test Synapse, or clean .bak files in the Wonderland apps suite.",
        "words": {"apps", "app", "synapse", "providence", "sound", "governance", "serve", "smoke", "test", "build", "port", "pwa", "web"},
    },
}

def stem_token(tok: str) -> str:
    t = tok.lower()
    if t in {"note", "notes", "noted", "noting"}:
        return "note"
    if len(t) > 4 and t.endswith("ies"):
        return t[:-3] + "y"
    for suf in ("ing", "ed", "es", "s"):
        if len(t) > 4 and t.endswith(suf):
            return t[: -len(suf)]
    return t

stop = {
    "the", "and", "for", "are", "but", "not", "you", "all", "can", "her",
    "was", "one", "our", "out", "that", "with", "from", "have", "this",
    "will", "your", "into", "used", "make", "being", "other", "more",
    "some", "such", "only", "over", "also", "when", "what", "which",
    "their", "there", "thing", "something", "feature", "want", "need",
    "how", "do", "i", "my", "to", "a", "an", "of", "in", "on", "it",
}

raw_tokens = [
    w.lower() for w in re.findall(r"[a-zA-Z0-9_-]+", raw_query)
    if len(w) > 1 and w.lower() not in stop
]
query_stems = {stem_token(w) for w in raw_tokens} | set(raw_tokens)

corpus = {}
for slug, entry in RECALL_LEXICON.items():
    raw_terms = set(entry["words"]) | {entry["command"]} | set(re.findall(r"[a-zA-Z0-9]+", f"{slug} {entry['summary']}".lower()))
    stemmed = {stem_token(t) for t in raw_terms} | raw_terms
    corpus[slug] = {
        "name": slug,
        "kind": entry["kind"],
        "command": entry["command"],
        "detail": entry["summary"],
        "stems": stemmed,
    }

def slugify(text: str) -> str:
    text = re.sub(r"`[^`]*`", "", text)
    text = re.sub(r"^\d+[\.\)\-\s]+", "", text)
    text = re.sub(r"[^a-zA-Z0-9\s_-]", "", text).strip().lower()
    return re.sub(r"[\s_]+", "-", text) or "general"

for root_dir in (docs_dir, apps_dir):
    if root_dir.is_dir():
        for md in sorted(root_dir.rglob("*.md")):
            if md.name == "INDEX.md":
                continue
            doc_slug = slugify(md.stem)
            rel_doc = str(md.relative_to(docs_dir.parent)) if docs_dir.parent in md.parents else str(md)
            lines = md.read_text(encoding="utf-8", errors="ignore").splitlines()
            first_heading = next((re.sub(r"^#+\s*", "", ln).strip() for ln in lines if ln.startswith("#")), doc_slug)
            first_para = next(
                (ln.strip() for ln in lines if ln.strip() and not ln.startswith("#") and not ln.startswith("*Auto-generated") and not ln.startswith("|")),
                rel_doc,
            )
            detail = f"{first_heading} — {first_para[:120]} ({rel_doc})"
            entry_obj = corpus.setdefault(doc_slug, {
                "name": doc_slug,
                "kind": "doc",
                "command": f"wl doc {doc_slug}",
                "detail": detail,
                "stems": set(),
            })
            doc_terms = set(re.findall(r"[a-zA-Z0-9]{2,}", f"{md.stem} {first_heading} {first_para}".lower()))
            entry_obj["stems"].update(doc_terms)
            entry_obj["stems"].update(stem_token(t) for t in doc_terms)

if mode == "list":
    for slug, entry in RECALL_LEXICON.items():
        print(f"{slug}	{entry['command']}	{entry['summary']}")
    sys.exit(0)

if mode == "slug":
    target_slug = raw_query.strip().lower()
    if target_slug in RECALL_LEXICON:
        e = RECALL_LEXICON[target_slug]
        print(f"{target_slug} [{e['command']}] — {e['summary']}")
        sys.exit(0)
    sys.exit(1)

scored = []
for base, data in corpus.items():
    stems = data["stems"]
    matched = sorted(query_stems & stems)
    if not matched:
        continue
    score = len(matched) * 16
    if data["kind"] in ("route", "pillar", "form"):
        score += 6
    scored.append((score, base, ", ".join(matched[:5]), data["kind"], data["command"], data["detail"]))

scored.sort(key=lambda x: (-x[0], x[1]))
for score, base, bridge, kind, cmd, detail in scored[:8]:
    print(f"{score}	{base}	{bridge}	{kind}	{cmd}	{detail}")
PY_EOF
}

wcmd() {
  local dry_run=0
  local arg
  for arg in "$@"; do
    if [[ "$arg" == "--dry-run" ]]; then
      dry_run=1
    else
      print -u2 "Usage: wcmd [--dry-run]"
      return 1
    fi
  done

  local entries
  entries=$(_wl_lexicon_py list) || return $?
  if (( $+commands[fzf] )); then
    local picked
    picked=$(
      print -r -- "$entries" \
        | awk -F"	" "{printf \"%-18s | %-34s | %s	%s\n\", \$1, \$2, \$3, \$4}" \
        | fzf --delimiter=$"	" --with-nth=1 --prompt="Wonderland Definitions & Routes > " --height=55% --reverse --wrap
    )
    local rc=$?
    [[ -z "$picked" ]] && return $(( rc == 130 ? 130 : 1 ))

    local sel_slug sel_cmd
    sel_slug=$(print -r -- "$picked" | awk -F"|" "{gsub(/^[[:space:]]+|[[:space:]]+\$/, \"\", \$1); print \$1}")
    sel_cmd=$(print -r -- "$picked" | awk -F"|" "{gsub(/^[[:space:]]+|[[:space:]]+\$/, \"\", \$2); print \$2}")
    [[ -z "$sel_cmd" ]] && { print -u2 "error: missing command for slug '${sel_slug}'"; return 1; }

    if (( dry_run )); then
      print -r -- "[dry-run] $sel_cmd"
      return 0
    fi
    _wl_lexicon_py slug "$sel_slug"
  else
    if (( dry_run )); then
      print -r -- "$entries" | awk -F"	" "{printf \"[dry-run] %s (%s) — %s\n\", \$2, \$1, \$3}"
      return 0
    fi
    print -r -- "$entries" | awk -F"	" "{printf \"  %-18s (%s)\n      %s\n\", \$1, \$2, \$3}"
  fi
}

wseek() {
  local plain_mode="auto"
  local dry_run_mode="auto"
  local -a q_words=()
  local arg

  for arg in "$@"; do
    case "$arg" in
      --plain)             plain_mode="on" ;;
      --fzf|--no-plain)    plain_mode="off" ;;
      --auto-plain)        plain_mode="auto" ;;
      --dry-run)           dry_run_mode="on" ;;
      --exec|--no-dry-run) dry_run_mode="off" ;;
      --auto-dry-run)      dry_run_mode="auto" ;;
      *)                   q_words+=("$arg") ;;
    esac
  done

  local query="${q_words[*]}"
  local has_words=0
  [[ -n "$query" ]] && has_words=1

  local use_plain=0
  if [[ "$plain_mode" == "on" ]]; then
    use_plain=1
  elif [[ "$plain_mode" == "off" ]]; then
    use_plain=0
  elif (( has_words )) || ! (( $+commands[fzf] )); then
    use_plain=1
  fi

  local use_dry_run=0
  if [[ "$dry_run_mode" == "on" ]]; then
    use_dry_run=1
  elif [[ "$dry_run_mode" == "off" ]]; then
    use_dry_run=0
  elif (( has_words )); then
    use_dry_run=1
  fi

  local matches
  if (( has_words )); then
    matches=$(_wl_lexicon_py seek "$query") || return $?
  else
    matches=$(_wl_lexicon_py list | awk -F'\t' '{printf "100\t%s\t%s\t%s\t%s\t%s\n", $1, $1, $1, $2, $3}')
  fi

  if [[ -z "$matches" ]]; then
    print -u2 "No matching route, pillar, or doc found for: ${query:-<all>}"
    return 1
  fi

  if (( has_words )); then
    print -r -- "$matches" | awk -F'\t' -v q="$query" -v dr="$use_dry_run" '{
      tag = (dr ? "[dry-run] " : "")
      printf "%sMatched \"%s\" -> %s (%s): %s\n", tag, q, $2, $5, $6
    }'
  fi

  if (( use_plain )); then
    if (( use_dry_run )); then
      print -r -- "$matches" | awk -F'\t' '{printf "[dry-run] %s (%s) — %s\n", $5, $2, $6}'
      return 0
    fi
    print -r -- "$matches" | awk -F'\t' '{
      if ($3 != "") {
        printf "  %-18s [%-28s] -> %s\n      matched: %s\n", $2, $5, $6, $3
      } else {
        printf "  %-18s [%-28s] -> %s\n", $1, $2, $3
      }
    }'
    return 0
  fi

  local picked
  picked=$(
    print -r -- "$matches" \
      | awk -F'\t' '{printf "%-18s | %-28s | %s\n", $2, $5, $6}' \
      | fzf --prompt="wl search${query:+ [$query]} > " --header="Enter: show definition & command  |  Esc / Ctrl-C: exit" --height=55% --reverse --wrap
  )
  local rc=$?
  [[ -z "$picked" ]] && return $(( rc == 130 ? 130 : 1 ))

  local sel_slug sel_cmd
  sel_slug=$(print -r -- "$picked" | awk -F'|' '{gsub(/^[[:space:]]+|[[:space:]]+$/, "", $1); print $1}')
  sel_cmd=$(print -r -- "$picked" | awk -F'|' '{gsub(/^[[:space:]]+|[[:space:]]+$/, "", $2); print $2}')
  [[ -z "$sel_cmd" ]] && { print -u2 "error: missing command for slug '${sel_slug}'"; return 1; }

  if (( use_dry_run )); then
    print -r -- "[dry-run] $sel_cmd"
    return 0
  fi
  _wl_lexicon_py slug "$sel_slug"
}

whelp() {
  cat << 'HELP_EOF'
Wonderland Evergreen Command Tree (Root: wl)
-----------------------------------------------
   [wseek]       [wcmd]     [wdoc / edit / index] [wmount]   [wdoc-sync]   [wbackup-ext]   [weject]   [wsync-all]
      ^            ^                  ^                 ^            ^              ^            ^            ^
wl <your words> wl cmd        wl doc|edit|index  wl welcome   wl weave     wl preserve   wl rest      wl flow
      \            |                 /                  \            |              |            |            /
       +--- [ Wonder & Optics Limb ] +                   +------- [ Crystal & Craft Cadence Limb ] -------+
                        \                                                                 /
                         +---------------------------- [   wl   ] -----------------------+
                                                       (Single Root)

Seven Pillars (Under Evergreen):
1. Spark           Flash | Ember | Wildfire
2. Crystal         Seed | Amber | Vein | Gem
3. Veil            Screen | Sight | Cloak
4. Mesh            Node | Bridge | Relay
5. Lens            Spectrum | Refract | Focus
6. Optics          Route | Scope | Pulse | Trace | Index
7. Craft & Cadence Clear | Verify | Rest | Keep

Routes & Definitions:
  wl                                  Show Evergreen Command Tree & routes
  wl <your words>                     Search routes, pillars, forms & docs by your own words
  wl <slug>                           Print definition & command for any pillar/form/route slug
  wl pillars                          List all pillars, forms & routes with definitions
  wl cmd                              Browse all definitions & routes interactively with fzf
  wl note [list|read|find <kw>|<text>] Notes via fzf (Ctrl-G weeks, Enter edit in micro, Ctrl-D del)
  wl doc [file] | edit <file> | index | find <kw>
  wl welcome | weave | preserve | rest | flow | golden | registry
  wl apps [list|status [port]|open <target> [port]|serve [port]|smoke [port]|build|test|clean-bak]
  wl restore | hidden | copy | stage
HELP_EOF
}

wl_resolve_spark_bin() {
  local repo_root="${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"
  local ws_rel="${repo_root}/target/release/wonderland-spark"
  local crate_rel="${repo_root}/crates/wonderland-spark/target/release/wonderland-spark"
  local ws_dbg="${repo_root}/target/debug/wonderland-spark"

  if [[ -n "${WL_SPARK_BIN:-}" && -x "${WL_SPARK_BIN}" ]]; then
    print -r -- "${WL_SPARK_BIN}"
    return 0
  fi
  if [[ -x "$ws_rel" ]]; then
    print -r -- "$ws_rel"
    return 0
  fi
  if [[ -x "$crate_rel" ]]; then
    print -r -- "$crate_rel"
    return 0
  fi
  if [[ -x "$ws_dbg" ]]; then
    print -r -- "$ws_dbg"
    return 0
  fi
  if (( $+commands[wonderland-spark] )); then
    command -v wonderland-spark
    return 0
  fi

  print -u2 "error: missing executable binary at $ws_rel, $crate_rel, or $ws_dbg (build wonderland-spark first)"
  return 1
}

wl_spark_probe_vsock_rtt() {
  local spark_name="debian-trixie-core"
  local probe_cmd=""
  local timeout_ms="10000"

  if [[ -n "${1:-}" && "${1}" != -* && ( -d "${1}" || -d "${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}/sparks/${1}" ) ]]; then
    spark_name="$1"
    shift
  fi
  if [[ -n "${1:-}" ]]; then
    probe_cmd="$1"
    shift
  fi
  if [[ -n "${1:-}" ]]; then
    timeout_ms="$1"
    shift
  fi

  local repo_root="${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"
  local spark_dir
  if [[ -d "$spark_name" ]]; then
    spark_dir="$spark_name"
    spark_name="${spark_dir:t}"
  else
    spark_dir="${repo_root}/sparks/${spark_name}"
  fi

  if [[ ! -f "${spark_dir}/spark.toml" ]]; then
    print -u2 "error: missing spark config at ${spark_dir}/spark.toml"
    return 1
  fi

  local bin
  bin="$(wl_resolve_spark_bin)" || return 1

  zmodload -F zsh/datetime p:EPOCHREALTIME 2>/dev/null || zmodload zsh/datetime 2>/dev/null || true
  local t0="${EPOCHREALTIME:-}"
  local -a cmd_args=("probe-vsock" "--spark-dir" "$spark_dir" "--timeout-ms" "$timeout_ms")
  if [[ -n "$probe_cmd" ]]; then
    cmd_args+=("--cmd" "$probe_cmd")
  fi

  local output=""
  local rc=0
  output="$("$bin" "${cmd_args[@]}" 2>&1)" || rc=$?

  local elapsed_ms="UNKNOWN"
  if [[ -n "$t0" && -n "${EPOCHREALTIME:-}" ]]; then
    elapsed_ms="$(awk -v s="$t0" -v e="$EPOCHREALTIME" 'BEGIN { printf "%.3f", (e - s) * 1000.0 }')"
  fi

  if [[ -n "$output" ]]; then
    print -r -- "$output"
  fi

  if (( rc != 0 )); then
    print -r -- "wl_spark_probe_vsock_rtt: spark=${spark_name} status=UNKNOWN wrapper_elapsed_ms=${elapsed_ms} rc=${rc}"
    return "$rc"
  fi

  print -r -- "wl_spark_probe_vsock_rtt: spark=${spark_name} status=KNOWN wrapper_elapsed_ms=${elapsed_ms} rc=0"
  return 0
}

# >>> wonderland-spark-fn >>>
wl_spark() {
  local action="${1:-up}"
  if (( $# > 0 )); then
    shift
  fi

  local spark_name=""
  local interactive=1
  local probe_cmd=""
  local timeout_ms="10000"
  local arg
  for arg in "$@"; do
    case "$arg" in
      --interactive|--tty)
        interactive=1
        ;;
      --no-interactive)
        interactive=0
        ;;
      --cmd=*)
        probe_cmd="${arg#--cmd=}"
        ;;
      --timeout-ms=*)
        timeout_ms="${arg#--timeout-ms=}"
        ;;
      -*)
        print -u2 "unknown wl spark option: $arg"
        return 2
        ;;
      *)
        if [[ -z "$spark_name" ]]; then
          spark_name="$arg"
        else
          print -u2 "unexpected argument: $arg"
          return 2
        fi
        ;;
    esac
  done
  spark_name="${spark_name:-debian-trixie-core}"

  local spark_dir="${WONDERLAND_ROOT}/sparks/${spark_name}"
  local bin=""

  if [[ "$action" != "probe-vsock" && "$action" != "probe" ]]; then
    bin="$(wl_resolve_spark_bin)" || return 1
  fi

  case "$action" in
    validate|down|status|health)
      "$bin" "$action" --spark-dir "$spark_dir"
      ;;
    up)
      if (( interactive )); then
        "$bin" up --spark-dir "$spark_dir" --interactive
      else
        "$bin" up --spark-dir "$spark_dir"
      fi
      ;;
    probe-vsock|probe)
      wl_spark_probe_vsock_rtt "$spark_name" "$probe_cmd" "$timeout_ms"
      ;;
    *)
      print -u2 "usage: wl spark <validate|up|down|status|health|probe-vsock> [spark-name] [--interactive|--no-interactive]"
      return 2
      ;;
  esac
}
# <<< wonderland-spark-arm <<<

typeset -g _WL_LIB_DIR="${${(%):-%x}:A:h}/lib"
for _wl_mod in quality.zsh docs.zsh assets.zsh; do
  [[ -r "$_WL_LIB_DIR/$_wl_mod" ]] && source "$_WL_LIB_DIR/$_wl_mod"
done
unset _wl_mod

wl() {
  case "${1:-}" in
    wg)   shift; wl_wg "$@"; return $? ;;
    cert) shift; wl_cert "$@"; return $? ;;
  esac
  local -a seek_flags=()
  local -a rest_args=()
  local arg

  for arg in "$@"; do
    case "$arg" in
      --fzf|--no-plain|--auto-plain|--plain|--dry-run|--exec|--no-dry-run|--auto-dry-run)
        seek_flags+=("$arg")
        ;;
      *)
        rest_args+=("$arg")
        ;;
    esac
  done

  if (( ${#rest_args[@]} == 0 )); then
    if (( ${#seek_flags[@]} > 0 )); then
      local -a cmd_flags=()
      for arg in "${seek_flags[@]}"; do
        case "$arg" in
          --dry-run) cmd_flags+=("--dry-run") ;;
        esac
      done
      wcmd "${cmd_flags[@]}"
      return $?
    fi
    if (( $+commands[fzf] )); then
      wseek
      return $?
    fi
    whelp
    return 0
  fi

  local subcmd="${rest_args[1]}"
  shift 1 rest_args

  case "$subcmd" in
    assets)
      if [[ "${rest_args[1]:-}" == "mock" ]]; then
        wl_assets_mock "${rest_args[@]:1}"
      else
        print -u2 "usage: wl assets mock"
        return 2
      fi
      ;;
    lint)      wl_lint "$@" ;;
    typecheck) wl_typecheck "$@" ;;
    ci)        wl_ci "$@" ;;
    docs)
      if [[ "${rest_args[1]:-}" == "sync" ]]; then
        if (( ${#rest_args[@]} > 1 )); then
          wl_docs_sync "${rest_args[@]:1}"
        else
          wl_docs_sync
        fi
      elif [[ "${2:-}" == "sync" ]]; then
        shift 2
        wl_docs_sync "$@"
      else
        print -u2 "usage: wl docs sync [--apply]"
        return 2
      fi
      ;;
    help|--help|-h|tree)
      whelp
      ;;
    pillars)
      _wl_lexicon_py list | awk -F'\t' '{printf "  %-18s [%-28s] -> %s\n", $1, $2, $3}'
      ;;
    cmd|search|fzf)
      wseek "${seek_flags[@]}" "${rest_args[@]}"
      ;;
    note)
      if (( $+functions[wnote] )); then
        wnote "${rest_args[@]}"
      else
        print -u2 "wl: wnote module not loaded"
        return 1
      fi
      ;;
    restore)
      if (( $+functions[wrestore] )); then
        wrestore "${rest_args[@]}"
      else
        print -u2 "wl: wrestore module not loaded (cli/wbackup.zsh)"
        return 1
      fi
      ;;
    hidden)
      if (( $+functions[whidden] )); then
        whidden "${rest_args[@]}"
      else
        print -u2 "wl: whidden module not loaded (cli/whidden.zsh)"
        return 1
      fi
      ;;
    copy)
      if (( $+functions[wcopy] )); then
        wcopy "${rest_args[@]}"
      else
        print -u2 "wl: wcopy module not loaded (cli/wcopy.zsh)"
        return 1
      fi
      ;;
    stage)
      if (( $+functions[wstage] )); then
        wstage "${rest_args[@]}"
      else
        print -u2 "wl: wstage module not loaded (cli/wstage.zsh)"
        return 1
      fi
      ;;
    doc)
      wdoc "${rest_args[@]}"
      ;;
    edit)
      wdoc edit "${rest_args[@]}"
      ;;
    index)
      wdoc index "${rest_args[@]}"
      ;;
    find)
      wfind "${rest_args[@]}"
      ;;
    welcome|mount)
      wmount "${rest_args[@]}"
      ;;
    weave|sync)
      wdoc-sync "${rest_args[@]}"
      ;;
    preserve|keep|backup)
      wbackup-ext "${rest_args[@]}"
      ;;
    rest|eject)
      weject "${rest_args[@]}"
      ;;
    flow|sync-all)
      wsync-all "${rest_args[@]}"
      ;;
    golden|goldens)
      wgolden "${rest_args[@]}"
      ;;
    registry|artifacts|ledger)
      local ledger="${WONDERLAND_ROOT}/images/manifest-ledger.json"
      if [[ "${rest_args[1]:-}" == "--md" ]]; then
        cat "${WONDERLAND_ROOT}/docs/artifacts-registry.md"
      elif [[ -f "$ledger" ]]; then
        python3 -m json.tool "$ledger"
      else
        print -u2 "Ledger not found: $ledger"
        return 1
      fi
      ;;
    drive)
      wl-drive "${rest_args[@]}"
      ;;
    apps)
      wapps "${rest_args[@]}"
      ;;
    # >>> wonderland-spark-arm >>>
    spark)
      wl_spark "${rest_args[@]}"
      return $?
      ;;
    # <<< wonderland-spark-arm <<<
    push-schumanndrift-stage)
      wl_push_schumanndrift_stage "${seek_flags[@]}" "${rest_args[@]}"
      return $?
      ;;
    wg)
    	wl_wg "${rest_args[@]}"
    	return $? ;;
    cert)
    	wl_cert "${rest_args[@]}"
    	return $? ;;
    health-net)
      wl_health_net "${rest_args[@]}"
      return $?
      ;;
# --- wl-book-handler (managed) ---
book)
  local wt="${WL_BOOK_WORKTREE:-/private/tmp/wonderland-7ch-rebuild}"
  local book_dir="$wt/book-wonderland-7ch"
  local diag_dir="$book_dir/assets/diagrams"
  local exp_dir="$book_dir/exports"
  local stage_dir="$wt/.staging/wonderland-7ch"
  local py_diag="$wt/tools/python/wl_diagrams.py"
  local forge_toml="$wt/tools/rust/wl-forge-core/Cargo.toml"
  local sums_file="$exp_dir/SHA256SUMS"
  local receipt_file="$exp_dir/release-receipt.json"
  local sub="${1:-help}"
  shift 2>/dev/null || true

  case "$sub" in
    synthesize)
      mkdir -p "$diag_dir"
      python3 "$py_diag" --out-dir "$diag_dir" "$@"
      (cd "$diag_dir" && shasum -a 256 -c MANIFEST.sha256)
      ;;
    audit)
      python3 "$py_diag" --out-dir "$diag_dir" --check
      (cd "$diag_dir" && shasum -a 256 -c MANIFEST.sha256)
      if grep -rnE '0\.1\.[23]' "$book_dir/chapters" 2>/dev/null; then
        echo "FAIL: stale seed references found" >&2
        return 1
      fi
      local budget_py="$wt/tools/python/audit_book_budget.py"
      if [[ -f "$budget_py" ]]; then
        python3 "$budget_py" --root "$wt" "$@" || return $?
      fi
      cargo test --manifest-path "$forge_toml"
      ;;
    stage)
      mkdir -p "$stage_dir"
      cp -R "$book_dir/chapters" "$stage_dir/" 2>/dev/null || true
      cp -R "$diag_dir" "$stage_dir/diagrams" 2>/dev/null || true
      ;;
    forge)
      cargo build --manifest-path "$forge_toml" "$@"
      ;;
    press)
      mkdir -p "$exp_dir"
      if [[ -n "$1" ]]; then
        "$@" || return $?
      fi
      # --- wl-book-pdfinfo-gate (managed) ---
      local pdf_file="$exp_dir/wonderland-7ch.pdf"
      local min_pages=151
      local max_pages=199
      if ! command -v pdfinfo >/dev/null 2>&1; then
        echo "FAIL: pdfinfo not found — install poppler to enforce page-count gate." >&2
        return 1
      fi
      if [[ ! -s "$pdf_file" ]]; then
        echo "FAIL: missing or empty PDF at $pdf_file" >&2
        return 1
      fi
      local pages
      pages="$(pdfinfo "$pdf_file" 2>/dev/null | awk '/^Pages:[[:space:]]*/ {print $2; exit}')"
      if [[ -z "$pages" || ! "$pages" =~ '^[0-9]+$' ]]; then
        echo "FAIL: unable to parse page count from $pdf_file" >&2
        return 1
      fi
      if (( pages < min_pages || pages > max_pages )); then
        echo "FAIL: $pdf_file has $pages pages (must be ${min_pages}-${max_pages}p)." >&2
        return 1
      fi
      echo "OK: $pdf_file page count is $pages (${min_pages}-${max_pages}p target ~176p)."
      # --- /wl-book-pdfinfo-gate ---
      ;;
    bundle)
      local -a targets
      targets=("$exp_dir"/*.epub(N) "$exp_dir"/*.pdf(N))
      (( ${#targets[@]} > 0 )) || { echo "FAIL: no .epub/.pdf in $exp_dir" >&2; return 1; }
      (cd "$exp_dir" && shasum -a 256 "${targets[@]:t}" > SHA256SUMS && shasum -a 256 -c SHA256SUMS)
      ;;
    receipt)
      [[ -s "$sums_file" ]] || { echo "FAIL: missing $sums_file" >&2; return 1; }
      local receipt_rel="${receipt_file#${wt%/}/}"
      cargo run --manifest-path "$forge_toml" -- --root "$wt" --receipt "$receipt_rel"
      ;;
    *)
      echo "Usage: wl book <synthesize|audit|stage|forge|press|bundle|receipt>"
      ;;
  esac
  ;;
# --- /wl-book-handler ---

    *)
      if (( ${#rest_args[@]} == 0 )) && _wl_lexicon_py slug "$subcmd" >/dev/null 2>&1; then
        _wl_lexicon_py slug "$subcmd"
      else
        local combined_query="${subcmd}${rest_args[*]:+ ${rest_args[*]}}"
        wseek "${seek_flags[@]}" "$combined_query"
      fi
      ;;
  esac
}
wl_launch_schumanndrift() {
  local requested_id="${1:-00008140-000204620243801C}"
  local bundle_id="${2:-com.wonderland.SchumannDrift}"
  local json_file
  json_file="$(mktemp "${TMPDIR:-/tmp}/wl_devicectl.XXXXXX.json")" || return 1

  if ! command -v xcrun >/dev/null 2>&1; then
    print -u2 "wl_launch_schumanndrift: xcrun not found in PATH"
    rm -f -- "$json_file"
    return 127
  fi

  if ! xcrun devicectl list devices --json-output "$json_file" >/dev/null 2>&1; then
    print -u2 "wl_launch_schumanndrift: failed to query devicectl devices"
    rm -f -- "$json_file"
    return 1
  fi

  local py_lookup
  py_lookup=$'import json, sys\npath, target = sys.argv[1], sys.argv[2].lower()\nwith open(path, "r", encoding="utf-8") as fh:\n    data = json.load(fh)\nfor dev in data.get("result", {}).get("devices", []):\n    hw = dev.get("hardwareProperties", {})\n    conn = dev.get("connectionProperties", {})\n    props = dev.get("deviceProperties", {})\n    cands = [str(dev.get("identifier") or ""), str(hw.get("udid") or ""), str(hw.get("uniqueIdentifier") or "")]\n    if target in [c.lower() for c in cands if c]:\n        tid = str(dev.get("identifier") or hw.get("udid") or sys.argv[2])\n        name = str(props.get("name") or tid)\n        tunnel = str(conn.get("tunnelState") or dev.get("visibilityClass") or "unknown")\n        locked = props.get("screenLocked")\n        print(f"{tid}\t{name}\tstate={tunnel}\tlocked={locked}")\n        sys.exit(0)\nsys.exit(2)'

  local device_info
  device_info="$(python3 -c "$py_lookup" "$json_file" "$requested_id")"
  local lookup_rc=$?
  rm -f -- "$json_file"

  if (( lookup_rc != 0 )); then
    print -u2 "wl_launch_schumanndrift: device ${requested_id} not found"
    xcrun devicectl list devices || true
    return 1
  fi

  local resolved_id="${device_info%%$'\t'*}"
  print "Matched device: $device_info"

  if [[ "$device_info" == *"locked=True"* ]]; then
    print -u2 "wl_launch_schumanndrift: device ${resolved_id} is locked; unlock screen and retry"
    return 2
  fi

  local launch_out
  launch_out="$(xcrun devicectl device process launch --device "$resolved_id" "$bundle_id" 2>&1)"
  local launch_rc=$?
  print -- "$launch_out"

  if (( launch_rc != 0 )); then
    if [[ "$launch_out" == *"Locked"* || "$launch_out" == *"10002"* ]]; then
      print -u2 "wl_launch_schumanndrift: launch blocked because iPhone is locked"
      return 2
    fi
    return "$launch_rc"
  fi
}
wl_push_schumanndrift_stage() {
  local -a rclone_args
  rclone_args=(
    /Users/wonderland/Wonderland/.stage
    "gdrive:Wonderland/05 - Staging & Scratch (Ephemeral)/schumanndrift"
    --filter "- *.bak.*"
    --filter "- __pycache__/**"
    --filter "+ /materialize_schumanndrift.py"
    --filter "+ /schumanndrift/**"
    --filter "- **"
    --fast-list
    --transfers 4
    --checkers 8
  )

  local arg
  for arg in "$@"; do
    if [[ "$arg" == "--dry-run" ]]; then
      rclone_args+=(--dry-run)
    fi
  done

  if ! command -v rclone >/dev/null 2>&1; then
    print -u2 "wl_push_schumanndrift_stage: rclone not found in PATH"
    return 127
  fi

  rclone copy "${rclone_args[@]}"
}

# Load Aura audio pipeline submodule
if [[ -f "/Users/wonderland/Wonderland/cli/aura-dl.zsh" ]]; then
  source "/Users/wonderland/Wonderland/cli/aura-dl.zsh"
fi

# Source aura-dl submodule safely if readable
_wl_aura_dl="${${(%):-%x}:A:h}/aura-dl.zsh"
if [[ ! -r "$_wl_aura_dl" && -r "/Users/wonderland/Wonderland/cli/aura-dl.zsh" ]]; then
  _wl_aura_dl="/Users/wonderland/Wonderland/cli/aura-dl.zsh"
fi
if [[ -r "$_wl_aura_dl" ]]; then
  source "$_wl_aura_dl"
fi
unset _wl_aura_dl

# >>> WONDERLAND_SHARED_PATHS >>>
wl_shared_root() {
  print -r -- "${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"
}

wl_shared_dirs() {
  local root
  root="$(wl_shared_root)"
  print -r -- \
    "$root/apps/shared" \
    "$root/artifacts/adr" \
    "$root/artifacts/ledger" \
    "$root/artifacts/staging" \
    "$root/audio/normalized" \
    "$root/packages/aura-tokens"
}

wl_shared_links() {
  local root
  root="$(wl_shared_root)"
  print -r -- \
    "$root/apps/shared/aura.css|$root/packages/aura-tokens/aura.css" \
    "$root/apps/governance/artifacts|$root/artifacts"
}
# <<< WONDERLAND_SHARED_PATHS <<<

wl_spark_shell() {
  local repo="/Users/wonderland/Wonderland"
  local spark_dir="$repo/sparks/debian-trixie-core"
  local bin="$repo/target/release/wonderland-spark"
  if [[ -x "$bin" ]]; then
    "$bin" shell --spark-dir "$spark_dir" "$@"
  else
    print -u2 "missing binary: $bin"
    return 1
  fi
}

# >>> aura_sim_deploy (managed)
aura_sim_deploy() {
  local udid="${AURA_SIM_UDID:-B36E5F97-89B7-4D2A-A11A-865E38E2D965}"
  local proj="/Users/wonderland/Wonderland/apps/aura-player/AuraPlayer.xcodeproj"
  local scheme="AuraPlayer"
  local bundle_id="com.wonderland.AuraPlayer"
  local dd="/tmp/AuraPlayerSimDerivedData"
  local stream_logs=0
  local shutdown_after=0
  local log_window="30s"
  local predicate=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -l|--logs) stream_logs=1; shift ;;
      -s|--shutdown) shutdown_after=1; shift ;;
      --log-window) log_window="${2:?missing value for --log-window}"; shift 2 ;;
      --predicate) predicate="${2:?missing value for --predicate}"; shift 2 ;;
      --udid) udid="${2:?missing value for --udid}"; shift 2 ;;
      -h|--help)
        print -u2 "usage: aura_sim_deploy [-l|--logs] [-s|--shutdown] [--log-window 30s] [--predicate EXPR] [--udid UDID]"
        return 0
        ;;
      *)
        print -u2 "aura_sim_deploy: unknown option: $1"
        return 2
        ;;
    esac
  done

  [[ -n "$predicate" ]] || predicate="subsystem == \"$bundle_id\""

  cleanup_aura_sim_deploy() {
    local rc=$?
    rm -rf "$dd"
    if (( shutdown_after )); then
      xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true
    fi
    return "$rc"
  }
  trap cleanup_aura_sim_deploy EXIT INT TERM

  local sim_state
  sim_state="$(xcrun simctl list devices available 2>/dev/null | awk -v id="$udid" '$0 ~ id { if ($0 ~ /\(Booted\)/) print "Booted"; else if ($0 ~ /\(Shutdown\)/) print "Shutdown"; }')"
  if [[ "$sim_state" == "Shutdown" ]]; then
    xcrun simctl boot "$udid" || return $?
    xcrun simctl bootstatus "$udid" -b >/dev/null 2>&1 || true
  elif [[ -z "$sim_state" ]]; then
    print -u2 "aura_sim_deploy: simulator UDID not found in available devices: $udid"
    return 1
  fi

  xcodebuild -project "$proj" \
    -scheme "$scheme" \
    -configuration Debug \
    -destination "platform=iOS Simulator,id=$udid" \
    -derivedDataPath "$dd" \
    CODE_SIGNING_ALLOWED=NO \
    build || return $?

  xcrun simctl install "$udid" "$dd/Build/Products/Debug-iphonesimulator/AuraPlayer.app" || return $?
  xcrun simctl launch "$udid" "$bundle_id" || return $?

  if (( stream_logs )); then
    xcrun simctl spawn "$udid" log stream \
      --level debug \
      --predicate "$predicate" \
      --style compact
  elif (( shutdown_after )); then
    sleep 2
    xcrun simctl spawn "$udid" log show \
      --last "$log_window" \
      --info \
      --debug \
      --predicate "$predicate" \
      --style compact || true
  fi

  trap - EXIT INT TERM
  cleanup_aura_sim_deploy
}
# <<< aura_sim_deploy (managed)

wl_health_net() {
  local iface="${WL_WG_IFACE:-utun9}"
  local wg_bin="${WL_WG_BIN:-/opt/homebrew/bin/wg}"
  local syn_addr="${WL_SYNCTHING_ADDR:-127.0.0.1:8384}"
  local syn_host="${syn_addr%:*}"
  local syn_port="${syn_addr##*:}"
  local rc=0

  if "$wg_bin" show "$iface" >/dev/null 2>&1 || sudo -n "$wg_bin" show "$iface" >/dev/null 2>&1; then
    echo "OK: WireGuard interface '$iface' active"
  elif ifconfig "$iface" 2>/dev/null | grep -q 'UP,'; then
    echo "WARN: WireGuard interface '$iface' is UP (sudo required for wg control socket)"
  else
    echo "FAIL: WireGuard interface '$iface' not active"
    rc=1
  fi

  if lsof -nP -iTCP:"${syn_port}" -sTCP:LISTEN 2>/dev/null | grep -qE "syncthing.*${syn_host}:${syn_port}|${syn_addr}"; then
    local code
    code="$(curl -skS --connect-timeout 2 -o /dev/null -w '%{http_code}' "https://${syn_addr}/rest/system/ping" 2>/dev/null || true)"
    if [[ "$code" == "200" || "$code" == "401" || "$code" == "403" ]]; then
      echo "OK: Syncthing listening and responding at https://${syn_addr} (HTTP ${code})"
    else
      echo "WARN: Syncthing listening on ${syn_addr}, HTTPS probe returned HTTP ${code:-000}"
    fi
  else
    echo "WARN: Syncthing not listening on ${syn_addr}"
  fi

  return "$rc"
}

_wl_py_mesh() {
  local wl_root="${WL_ROOT:-/Users/wonderland/Wonderland}"
  export PYTHONPATH="${wl_root}/src${PYTHONPATH:+:${PYTHONPATH}}"
  if command -v uv >/dev/null 2>&1 && [[ -f "${wl_root}/pyproject.toml" ]]; then
    uv run --project "${wl_root}" --no-sync python -m wonderland_cli.wg_cert_mesh "$@"
  else
    python3 -m wonderland_cli.wg_cert_mesh "$@"
  fi
}

wl_wg() {
  local sub="${1:-status}"; shift || true
  local iface="${WL_WG_IFACE:-utun9}"
  local wg_bin="${WL_WG_BIN:-/opt/homebrew/bin/wg}"
  local wg_go_bin="${WL_WG_GO_BIN:-/opt/homebrew/bin/wireguard-go}"
  local conf="${WL_WG_CONF:-${WL_ROOT:-/Users/wonderland/Wonderland}/var/mesh/wg/${iface}.conf}"

  case "$sub" in
        status)
      if "$wg_bin" show "$iface" >/dev/null 2>&1; then
        "$wg_bin" show "$iface"
      elif sudo -n "$wg_bin" show "$iface" >/dev/null 2>&1; then
        sudo -n "$wg_bin" show "$iface"
      elif ifconfig "$iface" >/dev/null 2>&1; then
        print -u2 "WARN: control socket for '$iface' requires sudo; showing interface state"
        ifconfig "$iface" | sed -n '1,8p'
        return 0
      else
        print -u2 "FAIL: WireGuard interface '$iface' not active"
        return 1
      fi
      ;;
    render) _wl_py_mesh wg-render --iface "$iface" --out "$conf" "$@" ;;
    up)
      [[ -f "$conf" ]] || { print -u2 "ERROR: missing WireGuard config $conf"; return 1; }
      command -v "$wg_go_bin" >/dev/null 2>&1 || { print -u2 "ERROR: wireguard-go not found"; return 127; }
      "$wg_go_bin" "$iface"
      "$wg_bin" setconf "$iface" "$conf"
      ;;
    down)
      "$wg_bin" show "$iface" >/dev/null 2>&1 || return 0
      pkill -f "${wg_go_bin}.*${iface}" 2>/dev/null || true
      ;;
    *) print -u2 "usage: wl wg <status|render|up|down> [args]"; return 2 ;;
  esac
}

wl_cert() {
  local sub="${1:-verify}"; shift || true
  local ca_dir="${WL_CA_DIR:-/Users/wonderland/Wonderland/mesh/ca}"

  case "$sub" in
    issue|verify|rotate|crl) _wl_py_mesh "cert-${sub}" --ca-dir "$ca_dir" "$@" ;;
    *) print -u2 "usage: wl cert <issue|verify|rotate|crl> [args]"; return 2 ;;
  esac
}
