#!/usr/bin/env zsh

wl-spec-status() {
  emulate -L zsh
  setopt pipefail

  local root="${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"
  local drive="${WONDERLAND_DRIVE_DIR:-$HOME/Library/CloudStorage/GoogleDrive-matthewm1384@gmail.com/My Drive/Wonderland}"
  local staging="${WONDERLAND_STAGING:-$drive/05 - Staging & Scratch (Ephemeral)}"

  print -r -- "WONDERLAND_ROOT=$root"
  print -r -- "WONDERLAND_DRIVE_DIR=$drive"
  print -r -- "WONDERLAND_STAGING=$staging"

  if pgrep -fl "rclone" >/dev/null 2>&1; then
    print -u2 -- "[WARN] Active rclone process detected:"
    pgrep -fl "rclone" >&2
  else
    print -r -- "RCLONE_DAEMON_STATUS=NONE"
  fi
}
