#!/usr/bin/env sh
set -- "$@"
i=0
n=$#
while [ "$i" -lt "$n" ]; do
  arg="$1"
  shift
  i=$((i + 1))
  case "$arg" in
    -Wl,--fix-cortex-a53-843419|--fix-cortex-a53-843419|-no-pie|*/self-contained/crt1.o)
      continue
      ;;
  esac
  set -- "$@" "$arg"
done
exec zig cc -target aarch64-linux-musl "$@"
