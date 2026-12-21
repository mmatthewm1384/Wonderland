#!/usr/bin/env zsh
set -euo pipefail

_wl_root() {
  local base="${_WL_LIB_DIR:h:h}"
  [[ -d "$base/.git" ]] || base="/Users/wonderland/Wonderland"
  git -C "$base" rev-parse --show-toplevel 2>/dev/null || print -r -- "$base"
}

_wl_venv_bin() {
  local root="$1" tool="$2"
  if [[ -x "$root/venv/bin/$tool" ]]; then
    print -r -- "$root/venv/bin/$tool"
  elif [[ -x "$root/.venv/bin/$tool" ]]; then
    print -r -- "$root/.venv/bin/$tool"
  else
    command -v "$tool" 2>/dev/null || true
  fi
}

wl_lint() {
  local root ruff_bin
  root="$(_wl_root)"
  ruff_bin="$(_wl_venv_bin "$root" ruff)"
  print -u2 "==> Running Ruff static analysis..."
  (
    cd "$root" &&
    RUFF_CACHE_DIR="$root/.ruff_cache" "$ruff_bin" check --cache-dir "$root/.ruff_cache" .
  )
}

wl_typecheck() {
  local root mypy_bin
  root="$(_wl_root)"
  mypy_bin="$(_wl_venv_bin "$root" mypy)"
  print -u2 "==> Running MyPy type checker..."
  (
    cd "$root" &&
    MYPY_CACHE_DIR="$root/.mypy_cache" \
      "$mypy_bin" --config-file pyproject.toml --explicit-package-bases wonderland scripts src/audio
  )
}

wl_ci() {
  wl_lint && wl_typecheck
}
