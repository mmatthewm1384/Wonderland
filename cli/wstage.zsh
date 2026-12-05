#!/usr/bin/env zsh
# Wonderland Staging & Drive Sync Module (cli/wstage.zsh)
# Provides: wstage, wl-drive-pull, wl-stage-apply

wl-drive-pull() {
  local -i dry_run=0
  local arg
  for arg in "$@"; do
    case "$arg" in
      --dry-run) dry_run=1 ;;
      *)
        print -u2 -- "[wl-drive-pull] Unknown option: $arg"
        return 2
        ;;
    esac
  done

  local wroot="${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"
  local stage_dir="$wroot/.stage"
  if (( dry_run )); then
    print -r -- "[wl-drive-pull] DRY-RUN mode enabled (no writes or process kills)."
  else
    mkdir -p "$stage_dir" || return 1
  fi

  local -a rsync_opts=(-av --progress)
  local -a rclone_opts=(--fast-list --transfers 4 --checkers 8)
  if (( dry_run )); then
    rsync_opts+=(--dry-run)
    rclone_opts+=(--dry-run)
  fi

  if [[ -d "${WONDERLAND_DRIVE_DIR:-}/Inbox" ]]; then
    print -r -- "[wl-drive-pull] Pulling from CloudStorage mount..."
    rsync "${rsync_opts[@]}" "$WONDERLAND_DRIVE_DIR/Inbox/" "$stage_dir/" || return 1
  else
    print -r -- "[wl-drive-pull] CloudStorage unavailable; running daemonless rclone copy..."
    rclone copy "${rclone_opts[@]}" "gdrive:Wonderland/Inbox" "$stage_dir/" || return 1
    if pgrep -fl "rclone mount" >/dev/null 2>&1; then
      if (( dry_run )); then
        print -r -- "[wl-drive-pull] DRY-RUN: Lingering rclone mount detected (would terminate in live mode)."
      else
        print -u2 -- "[wl-drive-pull] WARNING: Terminating lingering rclone mount..."
        pkill -f "rclone mount"
      fi
    fi
  fi

  [[ -d "$stage_dir" ]] && ls -la "$stage_dir"
}

wl-stage-apply() {
  local -i dry_run=0
  local arg
  for arg in "$@"; do
    case "$arg" in
      --dry-run) dry_run=1 ;;
      *)
        print -u2 -- "[wl-stage-apply] Unknown option: $arg"
        return 2
        ;;
    esac
  done

  local wroot="${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"
  local stage_dir="$wroot/.stage"
  local target_dir="$wroot/Inbox"

  if [[ ! -d "$stage_dir" ]] || [[ -z "$(ls -A "$stage_dir" 2>/dev/null)" ]]; then
    print -r -- "[wl-stage-apply] No files found in staging directory: $stage_dir"
    return 0
  fi

  if (( dry_run )); then
    print -r -- "[wl-stage-apply] DRY-RUN mode enabled (no source removal or directory deletion)."
    rsync -avn "$stage_dir/" "$target_dir/" || return 1
    return 0
  fi

  mkdir -p "$target_dir" || return 1
  rsync -av --remove-source-files "$stage_dir/" "$target_dir/" || return 1
  find "$stage_dir" -mindepth 1 -type d -empty -delete
  print -r -- "[wl-stage-apply] Promotion complete."
}

wstage() {
  local sub="${1:-status}"
  (( $# > 0 )) && shift
  case "$sub" in
    pull)  wl-drive-pull "$@" ;;
    apply) wl-stage-apply "$@" ;;
    status)
      local stage_dir="${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}/.stage"
      if [[ -d "$stage_dir" ]]; then
        ls -la "$stage_dir"
      else
        print -r -- "[wstage] Staging directory not created yet: $stage_dir"
      fi
      ;;
    -h|--help)
      print -r -- "Usage: wstage [status|pull|apply] [--dry-run]"
      ;;
    *)
      print -u2 -- "wstage: unknown subcommand '$sub' (use status, pull, or apply)"
      return 1
      ;;
  esac
}
