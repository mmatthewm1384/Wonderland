#!/usr/bin/env zsh
set -euo pipefail

WL_ROOT="${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"

wl_usage() {
  cat <<'EOF'
Usage: wl <subcommand> [options]

Subcommands:
  check                 Read-only audit of Option C layout, hashes, and Zsh syntax
  verify [--strict]     Read-only integrity check; --strict fails on missing golden payloads
  doctor                Read-only environment, Git, and Rust toolchain diagnostics
  rollback [--apply] [--ref <git-ref>] [--zshrc-bak <path>]
                        Dry-run by default; restore Git ref or ~/.zshrc backup with --apply
EOF
}

wl_check() {
  local failures=0
  local required_dirs=(
    adr
    cli/py
    crates
    guest/wl-vsock-agent
    images/golden-debian
    mesh/wireguard
    mesh/zones
    apps/macos
    apps/ios
    apps/shared
    docs/architecture
    docs/runbooks
    skills
  )

  echo "[check] root=${WL_ROOT}"
  if [[ ! -d "${WL_ROOT}" ]]; then
    echo "[FAIL] workspace root missing: ${WL_ROOT}" >&2
    return 1
  fi

  local d
  for d in "${required_dirs[@]}"; do
    if [[ -d "${WL_ROOT}/${d}" ]]; then
      echo "[OK] dir ${d}"
    else
      echo "[MISSING] dir ${d}"
      (( failures++ )) || true
    fi
  done

  if [[ -f "${WL_ROOT}/.gitignore" ]]; then
    echo "[OK] .gitignore present"
  else
    echo "[MISSING] .gitignore"
    (( failures++ )) || true
  fi

  local f
  for f in "${WL_ROOT}/cli"/*.zsh(N); do
    if zsh -n "$f"; then
      echo "[OK] zsh -n ${f}"
    else
      echo "[FAIL] zsh -n ${f}"
      (( failures++ )) || true
    fi
  done

  local sums="${WL_ROOT}/images/golden-debian/SHA256SUMS"
  if [[ -f "$sums" ]]; then
    if command -v shasum >/dev/null 2>&1; then
      (cd "${WL_ROOT}/images/golden-debian" && shasum -a 256 -c SHA256SUMS) || (( failures++ )) || true
    elif command -v sha256sum >/dev/null 2>&1; then
      (cd "${WL_ROOT}/images/golden-debian" && sha256sum -c SHA256SUMS) || (( failures++ )) || true
    else
      echo "[WARN] no SHA-256 verifier found (shasum/sha256sum)"
    fi
  else
    echo "[INFO] no SHA256SUMS at ${sums} (UNKNOWN/unseeded)"
  fi

  local validator="${WL_ROOT}/cli/py/validate_layout.py"
  if [[ -f "$validator" ]]; then
    local -a _wl_check_args=()
    local _wl_json_mode=0
    local _wl_arg
    for _wl_arg in "$@"; do
      if [[ "$_wl_arg" == "--warnings" ]]; then
        _wl_check_args+=(--warn-only)
      else
        _wl_check_args+=("$_wl_arg")
      fi
      if [[ "$_wl_arg" == "--json" ]]; then
        _wl_json_mode=1
      fi
    done

    if command -v python3 >/dev/null 2>&1; then
      if python3 "$validator" --root "${WL_ROOT}" "${_wl_check_args[@]}"; then
        (( _wl_json_mode == 0 )) && echo "[OK] validate_layout.py"
      else
        (( _wl_json_mode == 0 )) && echo "[FAIL] validate_layout.py"
        (( failures++ )) || true
      fi
    else
      echo "[WARN] python3 not found; skipped validate_layout.py"
    fi
  else
    echo "[INFO] validate_layout.py not present at ${validator}"
  fi

  return $(( failures > 0 ? 1 : 0 ))
}

wl_doctor() {
  echo "[doctor] WONDERLAND_ROOT=${WL_ROOT}"
  echo "[doctor] CARGO_HOME=${CARGO_HOME:-$HOME/.cargo}"
  echo "[doctor] RUSTUP_HOME=${RUSTUP_HOME:-$HOME/.rustup}"
  echo "[doctor] RUSTUP_DOWNLOAD_TIMEOUT=${RUSTUP_DOWNLOAD_TIMEOUT:-unset}"
  echo "[doctor] RUSTUP_CONCURRENT_DOWNLOADS=${RUSTUP_CONCURRENT_DOWNLOADS:-unset}"
  echo "[doctor] PATH=${PATH}"

  local cmd
  for cmd in git brew rustup rustc cargo python3 zsh; do
    if command -v "$cmd" >/dev/null 2>&1; then
      echo "[OK] ${cmd} -> $(command -v "$cmd")"
    else
      echo "[MISSING] ${cmd}"
    fi
  done

  if command -v rustc >/dev/null 2>&1; then
    rustc --version || true
    cargo --version || true
    rustup toolchain list || true
  fi

  if git -C "${WL_ROOT}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "[git] branch=$(git -C "${WL_ROOT}" rev-parse --abbrev-ref HEAD) head=$(git -C "${WL_ROOT}" rev-parse --short HEAD)"
    git -C "${WL_ROOT}" status --short || true
    git -C "${WL_ROOT}" remote -v || true
  else
    echo "[WARN] ${WL_ROOT} is not a Git work tree"
  fi
}

wl_rollback() {
  local apply=0
  local target_ref=""
  local zshrc_bak=""

  while (( $# > 0 )); do
    case "$1" in
      --apply) apply=1; shift ;;
      --ref) target_ref="${2:-}"; shift 2 ;;
      --zshrc-bak) zshrc_bak="${2:-}"; shift 2 ;;
      *) echo "wl rollback: unknown flag: $1" >&2; return 2 ;;
    esac
  done

  if [[ -n "$target_ref" ]]; then
    if (( apply == 0 )); then
      echo "[DRY-RUN] would run: git -C ${WL_ROOT} reset --hard ${target_ref}"
    else
      git -C "${WL_ROOT}" reset --hard "$target_ref"
    fi
  fi

  if [[ -n "$zshrc_bak" ]]; then
    [[ -f "$zshrc_bak" ]] || { echo "wl rollback: backup not found: $zshrc_bak" >&2; return 1; }
    if (( apply == 0 )); then
      echo "[DRY-RUN] would restore ${zshrc_bak} -> ${HOME}/.zshrc"
    else
      cp -p "$zshrc_bak" "${HOME}/.zshrc"
      echo "[OK] restored ${zshrc_bak} -> ${HOME}/.zshrc (run: zsh -n ~/.zshrc && source ~/.zshrc)"
    fi
  fi

  if [[ -z "$target_ref" && -z "$zshrc_bak" ]]; then
    echo "[rollback] nothing specified. Pass --ref <git-ref> and/or --zshrc-bak <path> (dry-run without --apply)."
    ls -1t "${HOME}"/.zshrc.bak.* 2>/dev/null | head -n 5 || true
  fi
}

subcmd="${1:-}"

# >>> WONDERLAND VERIFY SUBCOMMAND >>>
_wl_load_integrity_helper() {
  if typeset -f wl-verify-integrity >/dev/null 2>&1; then
    return 0
  fi

  local zshrc="${ZDOTDIR:-$HOME}/.zshrc"
  if [[ ! -r "$zshrc" ]]; then
    print -u2 "MISSING: unreadable $zshrc"
    return 1
  fi

  local block
  block=$(awk '
    /# >>> WONDERLAND INTEGRITY HELPERS >>>/ { capture=1; next }
    /# <<< WONDERLAND INTEGRITY HELPERS <<</ { capture=0; exit }
    capture { print }
  ' "$zshrc")

  if [[ -z "$block" ]]; then
    print -u2 "MISSING: WONDERLAND INTEGRITY HELPERS block in $zshrc"
    return 1
  fi

  eval "$block"
  typeset -f wl-verify-integrity >/dev/null 2>&1
}

_wl_verify_golden_strict() {
  local script_path="${(%):-%x}"
  [[ -n "$script_path" ]] || script_path="${0:-}"
  local repo_root="${script_path:A:h:h}"
  local golden_dir="$repo_root/images/golden-debian"
  local sums_file="$golden_dir/SHA256SUMS"
  local -a required=(
    "golden-debian-trixie-1.0.0.img"
    "vmlinuz"
    "initrd.img"
  )
  local missing=0
  local payload

  if [[ ! -r "$sums_file" ]]; then
    print -u2 "STRICT FAIL: unreadable $sums_file"
    return 1
  fi

  for payload in "${required[@]}"; do
    if [[ ! -s "$golden_dir/$payload" ]]; then
      print -u2 "STRICT FAIL: missing or empty golden payload $golden_dir/$payload"
      missing=1
    fi
  done

  if (( missing != 0 )); then
    return 1
  fi

  print "OK: strict golden payloads present in $golden_dir"
  return 0
}

wl_cmd_verify() {
  local strict=0

  while (( $# > 0 )); do
    case "$1" in
      --strict)
        strict=1
        shift
        ;;
      *)
        print -u2 "usage: wl verify [--strict]"
        return 2
        ;;
    esac
  done

  _wl_load_integrity_helper || return 1
  wl-verify-integrity || return $?

  if (( strict == 1 )); then
    _wl_verify_golden_strict || return $?
  fi

  return 0
}
# <<< WONDERLAND VERIFY SUBCOMMAND <<<

case "$subcmd" in
  check)    shift; wl_check "$@" ;;
  verify)    shift; wl_cmd_verify "$@" ;;
  doctor)   shift; wl_doctor "$@" ;;
  rollback) shift; wl_rollback "$@" ;;
  ""|-h|--help|help) wl_usage ;;
  *) echo "wl: unknown subcommand: ${subcmd}" >&2; wl_usage; exit 2 ;;
esac
