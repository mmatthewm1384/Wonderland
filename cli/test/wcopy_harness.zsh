#!/usr/bin/env zsh
set -u

WCOPY_FILE="${1:-/Users/wonderland/Wonderland/cli/wcopy.zsh}"
TMP_DIR="$(mktemp -d /tmp/wcopy_test.XXXXXX)"
trap 'rm -rf "$TMP_DIR"' EXIT

[[ -f "$WCOPY_FILE" ]] || { print -u2 -- "[FAIL] missing module: $WCOPY_FILE"; exit 1; }
zsh -n "$WCOPY_FILE" || { print -u2 -- "[FAIL] zsh -n failed: $WCOPY_FILE"; exit 1; }
print -r -- "[PASS] syntax check: $WCOPY_FILE"

verify_tmp_and_clip() {
  local label="$1"
  local tmp_candidate="$2"
  local expected_payload="$3"

  [[ -n "$tmp_candidate" && -f "$tmp_candidate" ]] || {
    print -u2 -- "[FAIL] $label: expected /tmp file to exist, got [$tmp_candidate]"
    return 1
  }

  local tmp_content clip_content
  tmp_content="$(<"$tmp_candidate")"
  clip_content="$(pbpaste)"

  [[ "$tmp_content" == "$expected_payload" ]] || {
    print -u2 -- "[FAIL] $label: /tmp file content mismatch:\nGOT:\n[$tmp_content]\nEXP:\n[$expected_payload]"
    return 1
  }

  [[ "$clip_content" == "$tmp_content" ]] || {
    print -u2 -- "[FAIL] $label: clipboard does not match /tmp file:\nCLIP:\n[$clip_content]\nTMP:\n[$tmp_content]"
    return 1
  }

  print -r -- "[PASS] $label (/tmp file + clipboard match)"
}

run_cases() {
  local target_mod="$1"
  local t="$2"
  source "$target_mod"

  if ! whence -w wcopy >/dev/null 2>&1; then
    print -u2 -- "[FAIL] wcopy function not defined"
    return 1
  fi
  print -r -- "[PASS] wcopy loaded"

  local f1="$t/a.txt"
  local f2="$t/b.txt"
  printf "l1\nl2\nl3\nl4\n\n" > "$f1"
  printf "s1\ns2\n" > "$f2"

  if wcopy >/dev/null 2>&1; then
    print -u2 -- "[FAIL] expected non-zero exit for zero args"
    return 1
  fi
  print -r -- "[PASS] zero-arg rejection"

  local stdin_out
  stdin_out="$(printf "raw" | wcopy)"
  local stdin_tmp
  stdin_tmp="$(print -r -- "$stdin_out" | perl -ne 'if (/\/tmp\/wcopy\.stdin\.[A-Za-z0-9]+/) { print $&; exit }')"
  local exp_stdin=$'stdin  <pipe>\n---\nraw'
  verify_tmp_and_clip "stdin pipe" "$stdin_tmp" "$exp_stdin" || return 1

  wcopy "$f1" >/dev/null
  local c1 got exp
  c1="$(realpath "$f1")"
  exp="a.txt  ${c1}"$'\n---\nl1\nl2\nl3\nl4'
  verify_tmp_and_clip "single-file header and body" "/tmp/wcopy.a.txt" "$exp" || return 1

  wcopy "$f1" 2:3 >/dev/null
  exp="a.txt  ${c1}"$'\n---\nl2\nl3'
  verify_tmp_and_clip "line-range slicing (2:3)" "/tmp/wcopy.a.txt" "$exp" || return 1

  wcopy "$f1" 2 3 >/dev/null
  exp="a.txt  ${c1}"$'\n---\nl2\nl3'
  verify_tmp_and_clip "space-separated line range (2 3)" "/tmp/wcopy.a.txt" "$exp" || return 1

  wcopy "$f1" 2: >/dev/null
  exp="a.txt  ${c1}"$'\n---\nl2\nl3\nl4'
  verify_tmp_and_clip "open-start line range (2:)" "/tmp/wcopy.a.txt" "$exp" || return 1

  wcopy "$f1" :2 >/dev/null
  exp="a.txt  ${c1}"$'\n---\nl1\nl2'
  verify_tmp_and_clip "open-end range (:2)" "/tmp/wcopy.a.txt" "$exp" || return 1

  local multi_out
  multi_out="$(wcopy "$f1" "$f2")"
  local multi_tmp
  multi_tmp="$(print -r -- "$multi_out" | perl -ne 'if (/\/tmp\/wcopy\.multi\.[A-Za-z0-9]+/) { print $&; exit }')"
  local c2
  c2="$(realpath "$f2")"
  exp="a.txt  ${c1}"$'\n---\nl1\nl2\nl3\nl4\n\nb.txt  '"${c2}"$'\n---\ns1\ns2'
  verify_tmp_and_clip "multi-file output" "$multi_tmp" "$exp" || return 1

  if wcopy "$f1" "$f2" 1:2 >/dev/null 2>&1; then
    print -u2 -- "[FAIL] expected error for multi-file line range"
    return 1
  fi
  print -r -- "[PASS] multi-file line-range rejection"

  local missing_only="$t/does_not_exist_12345.txt"
  local err_file="$t/missing_only.err"
  local rc_missing=0
  wcopy "$missing_only" >/dev/null 2>"$err_file" || rc_missing=$?
  local err_missing
  err_missing="$(<"$err_file")"
  (( rc_missing != 0 )) || {
    print -u2 -- "[FAIL] expected non-zero exit for missing file, got $rc_missing"
    return 1
  }
  [[ "$err_missing" == *"[wcopy] Warning: File not found: $missing_only"* ]] || {
    print -u2 -- "[FAIL] missing stderr warning for missing file: [$err_missing]"
    return 1
  }
  print -r -- "[PASS] missing-file exit code ($rc_missing) and stderr warning"

  local err_mixed="$t/missing_mixed.err"
  local rc_mixed=0
  wcopy "$missing_only" "$f2" >/dev/null 2>"$err_mixed" || rc_mixed=$?
  local err_mixed_txt
  err_mixed_txt="$(<"$err_mixed")"
  (( rc_mixed == 0 )) || {
    print -u2 -- "[FAIL] expected exit 0 when at least one file resolves, got $rc_mixed"
    return 1
  }
  [[ "$err_mixed_txt" == *"[wcopy] Warning: File not found: $missing_only"* ]] || {
    print -u2 -- "[FAIL] missing stderr warning in mixed call: [$err_mixed_txt]"
    return 1
  }
  exp="b.txt  ${c2}"$'\n---\ns1\ns2'
  verify_tmp_and_clip "mixed missing + valid file warning and output" "/tmp/wcopy.b.txt" "$exp" || return 1

  local fake_root="$t/root"
  local cwd_dir="$t/elsewhere"
  mkdir -p "$fake_root/.backups" "$cwd_dir"
  local root_file="$fake_root/root_doc.txt"
  local bak_file="$fake_root/.backups/snap_doc.txt"
  printf "root_line_1\nroot_line_2\n" > "$root_file"
  printf "bak_line_1\nbak_line_2\n" > "$bak_file"

  local orig_pwd="$PWD"
  local had_root="${WONDERLAND_ROOT+set}"
  local prev_root="${WONDERLAND_ROOT-}"
  export WONDERLAND_ROOT="$fake_root"
  cd "$cwd_dir" || return 1

  wcopy "root_doc.txt" >/dev/null
  local c_root
  c_root="$(realpath "$root_file")"
  exp="root_doc.txt  ${c_root}"$'\n---\nroot_line_1\nroot_line_2'
  verify_tmp_and_clip "WONDERLAND_ROOT resolution" "/tmp/wcopy.root_doc.txt" "$exp" || {
    cd "$orig_pwd" || true
    [[ "$had_root" == "set" ]] && export WONDERLAND_ROOT="$prev_root" || unset WONDERLAND_ROOT
    return 1
  }

  wcopy "snap_doc.txt" >/dev/null
  local c_bak
  c_bak="$(realpath "$bak_file")"
  exp="snap_doc.txt  ${c_bak}"$'\n---\nbak_line_1\nbak_line_2'
  verify_tmp_and_clip ".backups resolution" "/tmp/wcopy.snap_doc.txt" "$exp" || {
    cd "$orig_pwd" || true
    [[ "$had_root" == "set" ]] && export WONDERLAND_ROOT="$prev_root" || unset WONDERLAND_ROOT
    return 1
  }

  cd "$orig_pwd" || true
  [[ "$had_root" == "set" ]] && export WONDERLAND_ROOT="$prev_root" || unset WONDERLAND_ROOT
}

run_cases "$WCOPY_FILE" "$TMP_DIR"
