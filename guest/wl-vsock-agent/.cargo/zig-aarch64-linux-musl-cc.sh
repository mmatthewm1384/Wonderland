#!/usr/bin/env sh
set -eu
out=""
for arg in "$@"; do
  case "$arg" in
    -no-pie|--fix-cortex-a53-843419|-Wl,--fix-cortex-a53-843419|*/self-contained/crt1.o)
      continue
      ;;
  esac
  out="$out $(printf '%s' "$arg" | sed "s/'/'\\\\''/g; s/^/'/; s/$/'/")"
done
eval "exec zig cc -target aarch64-linux-musl$out"
