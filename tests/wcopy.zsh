#!/usr/bin/env zsh
set -u

TARGET_SCRIPT="/Users/wonderland/Wonderland/test/wcopy.zsh"
TMP_DIR="$(mktemp -d /tmp/wcopy_test.XXXXXX)"
trap 'rm -rf "$TMP_DIR"' EXIT

# 1. Read-only existence and syntax check
[[ -f "$TARGET_SCRIPT" ]] || { print -u2 -- "[FAIL] missing test script: $TARGET_SCRIPT"; exit 1; }
zsh -n "$TARGET_SCRIPT" || { print -u2 -- "[FAIL] zsh -n failed on $TARGET_SCRIPT"; exit 1; }
print -r -- "[PASS] syntax check passed: $TARGET_SCRIPT"

# 2. Load test script in a subshell and exercise wcopy behaviors
zsh -c '
  set -u
  source "'"$TARGET_SCRIPT"'"

  if ! (( $+functions[wcopy] )); then
    print -u2 -- "[FAIL] wcopy function not defined by $TARGET_SCRIPT"
    exit 1
  fi
  print -r -- "[PASS] wcopy function loaded"

  tmp_dir="'"$TMP_DIR"'"
  f1="$tmp_dir/alpha.txt"
  f2="$tmp_dir/beta.txt"
  printf "line1\nline2\nline3\nline4\n\n" > "$f1"
  printf "second_a\nsecond_b\n" > "$f2"

  # A. Missing arguments should fail non-zero
  if wcopy >/dev/null 2>&1; then
    print -u2 -- "[FAIL] expected non-zero exit when called with no args"
    exit 1
  fi
  print -r -- "[PASS] zero-arg error handling"

  # B. Stdin pipe copy
  printf "raw-pipe-payload" | wcopy >/dev/null
  got_stdin="$(pbpaste)"
  [[ "$got_stdin" == "raw-pipe-payload" ]] || {
    print -u2 -- "[FAIL] stdin mismatch: got [$got_stdin]"
    exit 1
  }
  print -r -- "[PASS] stdin pipe copy"

  # C. Single file header + separator + trailing blank line trim
  wcopy "$f1" >/dev/null
  got_single="$(pbpaste)"
  canon_f1="$(realpath "$f1")"
  expected_single=$'"alpha.txt  '"$canon_f1"$'\n---\nline1\nline2\nline3\nline4"'
  [[ "$got_single" == "$expected_single" ]] || {
    print -u2 -- "[FAIL] single-file mismatch:\nGOT:\n[$got_single]\nEXP:\n[$expected_single]"
    exit 1
  }
  print -r -- "[PASS] single-file canonical header and trailing blank line trim"

  # D. Line-range slicing (2:3)
  wcopy "$f1" 2:3 >/dev/null
  got_range="$(pbpaste)"
  expected_range=$'"alpha.txt  '"$canon_f1"$'\n---\nline2\nline3"'
  [[ "$got_range" == "$expected_range" ]] || {
    print -u2 -- "[FAIL] line-range mismatch:\nGOT:\n[$got_range]\nEXP:\n[$expected_range]"
    exit 1
  }
  print -r -- "[PASS] line-range slicing"

  # E. Multi-file invocation
  wcopy "$f1" "$f2" >/dev/null
  got_multi="$(pbpaste)"
  canon_f2="$(realpath "$f2")"
  expected_multi=$'"alpha.txt  '"$canon_f1"$'\n---\nline1\nline2\nline3\nline4\n\nbeta.txt  '"$canon_f2"$'\n---\nsecond_a\nsecond_b"'
  [[ "$got_multi" == "$expected_multi" ]] || {
    print -u2 -- "[FAIL] multi-file mismatch:\nGOT:\n[$got_multi]\nEXP:\n[$expected_multi]"
    exit 1
  }
  print -r -- "[PASS] multi-file headers and ordering"

  # F. Reject line range on multiple files
  if wcopy "$f1" "$f2" 1:2 >/dev/null 2>&1; then
    print -u2 -- "[FAIL] expected error when combining line range with multiple files"
    exit 1
  fi
  print -r -- "[PASS] multi-file line-range rejection"
'
