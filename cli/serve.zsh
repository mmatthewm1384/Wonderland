#!/usr/bin/env zsh
set -euo pipefail

# >>> WONDERLAND_SHARED_PATHS >>>
wl_serve_root() {
  print -r -- "${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"
}

wl_serve_apps_dir() {
  print -r -- "$(wl_serve_root)/apps"
}

wl_serve_shared_css() {
  print -r -- "$(wl_serve_apps_dir)/shared/aura.css"
}

wl_serve_artifacts_dir() {
  print -r -- "$(wl_serve_root)/artifacts"
}
# <<< WONDERLAND_SHARED_PATHS <<<
