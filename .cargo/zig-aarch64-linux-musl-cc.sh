#!/usr/bin/env zsh
set -euo pipefail
ZIG_BIN="${ZIG_BIN:-$(command -v zig || true)}"
for candidate in "$ZIG_BIN" /opt/homebrew/bin/zig /usr/local/bin/zig; do
  if [[ -n "$candidate" && -x "$candidate" ]]; then
    filtered=()
    for arg in "$@"; do
      case "$arg" in
        */self-contained/crt1.o|*/self-contained/crti.o|*/self-contained/crtbegin.o|*/self-contained/crtend.o|*/self-contained/crtn.o)
          ;;
        *)
          filtered+=("$arg")
          ;;
      esac
    done
    exec "$candidate" cc -target aarch64-linux-musl "${filtered[@]}"
  fi
done
echo "zig binary not found in PATH or Homebrew prefixes" >&2
exit 127
