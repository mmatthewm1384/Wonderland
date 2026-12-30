#!/usr/bin/env zsh
# >>> WL_STRICT_EXEC_GUARD >>>
if [[ "${ZSH_EVAL_CONTEXT}" != *:file* ]]; then
  set -euo pipefail
fi
# <<< WL_STRICT_EXEC_GUARD >>>

WL_ROOT="${WONDERLAND_ROOT:-/Users/wonderland/Wonderland}"

wl_usage() {
  cat <<'EOF'
Usage: wl <subcommand> [options]

Subcommands:
  check                 Read-only audit of Option C layout, hashes, and Zsh syntax
  verify [--strict] [--json]
                        Read-only integrity check; --strict fails on missing golden payloads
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
      failures=$((failures + 1))
    fi
  done

  if [[ -f "${WL_ROOT}/.gitignore" ]]; then
    echo "[OK] .gitignore present"
  else
    echo "[MISSING] .gitignore"
    failures=$((failures + 1))
  fi

  local f
  for f in "${WL_ROOT}/cli"/*.zsh(N); do
    if zsh -n "$f"; then
      echo "[OK] zsh -n ${f}"
    else
      echo "[FAIL] zsh -n ${f}"
      failures=$((failures + 1))
    fi
  done

  local sums="${WL_ROOT}/images/golden-debian/SHA256SUMS"
  if [[ -f "$sums" ]]; then
    if command -v shasum >/dev/null 2>&1; then
      (cd "${WL_ROOT}/images/golden-debian" && shasum -a 256 -c SHA256SUMS) || failures=$((failures + 1))
    elif command -v sha256sum >/dev/null 2>&1; then
      (cd "${WL_ROOT}/images/golden-debian" && sha256sum -c SHA256SUMS) || failures=$((failures + 1))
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
        failures=$((failures + 1))
      fi
    else
      echo "[WARN] python3 not found; skipped validate_layout.py"
    fi
  else
    echo "[INFO] validate_layout.py not present at ${validator}"
  fi

  return $(( failures > 0 ? 1 : 0 ))

  return "${failures}"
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

_wl_json_escape() {
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  s="${s//$'\n'/\\n}"
  s="${s//$'\r'/\\r}"
  s="${s//$'\t'/\\t}"
  print -r -- "$s"
}

_wl_latest_zshrc_manifest() {
  local manifest_dir="${WL_ROOT}/.manifests"
  local -a manifests=("$manifest_dir"/zshrc-*.sha256(N.On))
  if (( ${#manifests[@]} > 0 )); then
    print -r -- "${manifests[1]}"
  fi
}

wl_cmd_verify() {
  local strict=0
  local json_out=0

  while (( $# > 0 )); do
    case "$1" in
      --strict)
        strict=1
        shift
        ;;
      --json)
        json_out=1
        shift
        ;;
      *)
        print -u2 "usage: wl verify [--strict] [--json]"
        return 2
        ;;
    esac
  done

  local out_fd=1
  (( json_out == 1 )) && out_fd=2

  local verify_rc=0
  local strict_status="SKIP"
  local overall_rc=0

  if ! { _wl_load_integrity_helper && wl-verify-integrity; } >&"$out_fd"; then
    verify_rc=$?
    overall_rc="$verify_rc"
  fi

  if (( strict == 1 )); then
    if _wl_verify_golden_strict >&"$out_fd"; then
      strict_status="OK"
    else
      strict_status="FAIL"
      overall_rc=1
    fi
  fi

  if (( json_out == 1 )); then
    local overall_status="OK"
    local integrity_status="OK"
    local manifest_path
    manifest_path="$(_wl_latest_zshrc_manifest)"
    local head_sha=""

    (( overall_rc != 0 )) && overall_status="FAIL"
    (( verify_rc != 0 )) && integrity_status="FAIL"

    if git -C "${WL_ROOT}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      head_sha="$(git -C "${WL_ROOT}" rev-parse --short HEAD 2>/dev/null || true)"
    fi

    if command -v jq >/dev/null 2>&1; then
      jq -n \
        --arg repo "${WL_ROOT}" \
        --arg head "$head_sha" \
        --arg status "$overall_status" \
        --argjson exit_code "$overall_rc" \
        --argjson strict "$( (( strict == 1 )) && print true || print false )" \
        --arg integrity_status "$integrity_status" \
        --arg strict_status "$strict_status" \
        --arg latest_manifest "$manifest_path" \
        '{
          repo: $repo,
          head: $head,
          status: $status,
          exit_code: $exit_code,
          strict: $strict,
          integrity: { status: $integrity_status, latest_manifest: $latest_manifest },
          golden_strict: { status: $strict_status }
        }'
    else
      printf '{"repo":"%s","head":"%s","status":"%s","exit_code":%d,"strict":%s,"integrity":{"status":"%s","latest_manifest":"%s"},"golden_strict":{"status":"%s"}}\n' \
        "$(_wl_json_escape "${WL_ROOT}")" \
        "$(_wl_json_escape "$head_sha")" \
        "$(_wl_json_escape "$overall_status")" \
        "$overall_rc" \
        "$( (( strict == 1 )) && print true || print false )" \
        "$(_wl_json_escape "$integrity_status")" \
        "$(_wl_json_escape "$manifest_path")" \
        "$(_wl_json_escape "$strict_status")"
    fi
  fi

  return "$overall_rc"
}
# <<< WONDERLAND VERIFY SUBCOMMAND <<<

# >>> WL_DISPATCH_EXEC_GUARD >>>
if [[ "${ZSH_EVAL_CONTEXT}" != *:file* ]]; then
  case "$subcmd" in
    check)    shift; wl_check "$@" ;;
    verify)    shift; wl_cmd_verify "$@" ;;
    doctor)   shift; wl_doctor "$@" ;;
    rollback) shift; wl_rollback "$@" ;;
    ""|-h|--help|help) wl_usage ;;
    *) echo "wl: unknown subcommand: ${subcmd}" >&2; wl_usage; exit 2 ;;
  esac
fi
# <<< WL_DISPATCH_EXEC_GUARD >>>

# >>> WL_SANDISK_CRYPTO_GUARD >>>
wl_check_sandisk_crypto() {
  local -a vols=("SANDISK_VAULT" "SANDISK_HOT" "SANDISK_SCRATCH")
  local container="${WL_SANDISK_CONTAINER:-disk5}"

  command -v python3 >/dev/null 2>&1 || {
    echo "FAIL: python3 not found on PATH" >&2
    return 1
  }

  local vol
  for vol in "${vols[@]}"; do
    if [[ ! -d "/Volumes/${vol}" ]]; then
      echo "FAIL: missing mount /Volumes/${vol}" >&2
      return 1
    fi
  done

  python3 - "$container" "${vols[@]}" <<'PY'
import plistlib
import re
import subprocess
import sys
from typing import Dict, Optional, Tuple

container = sys.argv[1]
targets = sys.argv[2:]

def check_via_plist() -> Optional[Dict[str, Tuple[bool, str]]]:
    proc = subprocess.run(
        ["diskutil", "apfs", "list", "-plist", container],
        capture_output=True,
        text=False,
        check=False,
    )
    if proc.returncode != 0 or not proc.stdout:
        return None
    try:
        data = plistlib.loads(proc.stdout)
    except Exception:
        return None

    found: Dict[str, Tuple[bool, str]] = {}
    def walk(obj):
        if isinstance(obj, dict):
            name = obj.get("Name")
            if isinstance(name, str) and name in targets:
                encrypted = bool(obj.get("Encryption", False)) or bool(obj.get("FileVault", False))
                locked = bool(obj.get("Locked", False))
                state = "Encrypted (Unlocked)" if (encrypted and not locked) else f"encrypted={encrypted},locked={locked}"
                found[name] = (encrypted and not locked, state)
            for v in obj.values():
                walk(v)
        elif isinstance(obj, list):
            for v in obj:
                walk(v)
    walk(data)
    return found if found else None

def check_via_text() -> Dict[str, Tuple[bool, str]]:
    proc = subprocess.run(
        ["diskutil", "apfs", "list", container],
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0:
        raise RuntimeError(f"unable to query APFS container {container}")

    found: Dict[str, Tuple[bool, str]] = {}
    current_name = None
    current_fv = None

    def flush():
        if current_name in targets:
            fv = (current_fv or "unknown").strip()
            ok = fv.startswith("Yes (Unlocked)")
            found[current_name] = (ok, fv)

    for line in proc.stdout.splitlines():
        if line.lstrip().startswith("+-> Volume "):
            flush()
            current_name = None
            current_fv = None
        m_name = re.search(r"\bName:\s+([A-Za-z0-9_-]+)", line)
        if m_name:
            current_name = m_name.group(1)
        m_fv = re.search(r"\bFileVault:\s+(.+)$", line)
        if m_fv:
            current_fv = m_fv.group(1)
    flush()
    return found

try:
    results = check_via_plist()
    if results is None:
        results = check_via_text()
except Exception as exc:
    print(f"FAIL: {exc}", file=sys.stderr)
    sys.exit(1)

failed = 0
for vol in targets:
    if vol not in results:
        print(f"FAIL: {vol} not found in APFS container {container}", file=sys.stderr)
        failed = 1
        continue
    ok, state = results[vol]
    if not ok:
        print(f"FAIL: {vol} FileVault state is '{state}' (expected 'Yes (Unlocked)')", file=sys.stderr)
        failed = 1

sys.exit(1 if failed else 0)
PY
}

# >>> WL_OFFLOAD_ROLL >>>
wl_offload_roll() {
  local src="${1:?source roll path required}"
  local roll="${2:?roll id required}"
  local dest="/Volumes/SANDISK_HOT/Shoots/${roll}"
  local work_dir="/Volumes/SANDISK_SCRATCH/Work"
  local ledger="${work_dir}/offload_ledger.jsonl"

  mkdir -p "$dest" "$work_dir"
  rsync -a --progress "${src%/}/" "$dest/" || return 1

  (
    cd "$dest" || exit 1
    find . -type f ! -name 'SHA256SUMS' -print0 | LC_ALL=C sort -z | xargs -0 shasum -a 256 > SHA256SUMS
    shasum -a 256 -c SHA256SUMS >/dev/null
  ) || {
    echo "FAIL: SHA256SUMS verification failed for ${roll}" >&2
    return 1
  }

  python3 - "$roll" "$src" "$dest" "$ledger" <<'PY'
import datetime
import hashlib
import json
import os
import sys

roll, src, dest, ledger = sys.argv[1:5]
sums_path = os.path.join(dest, "SHA256SUMS")

with open(sums_path, "rb") as fh:
    sums_lines = [line for line in fh.read().splitlines() if line.strip()]
    sums_sha256 = hashlib.sha256(b"\n".join(sums_lines) + b"\n").hexdigest()

record = {
    "ts_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
    "roll": roll,
    "src": os.path.abspath(src),
    "dest": dest,
    "file_count": len(sums_lines),
    "sha256sums_sha256": sums_sha256,
    "status": "VERIFIED",
}

with open(ledger, "a", encoding="utf-8") as out:
    out.write(json.dumps(record, sort_keys=True) + "\n")
PY
}
# <<< WL_OFFLOAD_ROLL <<<

wl_offload_roll_guarded() {
  wl_check_sandisk_crypto || {
    echo "ABORT: SanDisk APFS pre-flight guard failed; refusing to offload." >&2
    return 1
  }
  wl_offload_roll "$@"
}
# <<< WL_SANDISK_CRYPTO_GUARD <<<

# >>> WL_COMPLIANCE_2257_AUDIT >>>
wl_audit_compliance_2257() {
  local bundle="${WL_COMPLIANCE_BUNDLE:-/Volumes/SANDISK_VAULT/compliance_2257.sparsebundle}"
  local mount_root="/tmp/wl_2257_ro.$$"
  local ledger="/Volumes/SANDISK_SCRATCH/Work/compliance_audit_ledger.jsonl"
  local rc=0
  local attached_dev=""
  local mounted_path=""

  if command -v wl_check_sandisk_crypto >/dev/null 2>&1; then
    wl_check_sandisk_crypto || {
      echo "ABORT: SanDisk APFS pre-flight guard failed." >&2
      return 1
    }
  fi

  if [[ ! -e "$bundle" ]]; then
    echo "FAIL: compliance bundle not found: ${bundle}" >&2
    return 1
  fi

  mkdir -p "$mount_root" "/Volumes/SANDISK_SCRATCH/Work"

  _wl_2257_cleanup() {
    if [[ -n "$attached_dev" ]]; then
      hdiutil detach "$attached_dev" >/dev/null 2>&1 || hdiutil detach -force "$attached_dev" >/dev/null 2>&1 || true
    elif [[ -n "$mounted_path" && -d "$mounted_path" ]]; then
      hdiutil detach "$mounted_path" >/dev/null 2>&1 || hdiutil detach -force "$mounted_path" >/dev/null 2>&1 || true
    fi
    rmdir "$mount_root" 2>/dev/null || true
  }

  trap '_wl_2257_cleanup' EXIT INT TERM

  local attach_plist
  attach_plist="$(hdiutil attach -readonly -nobrowse -noverify -mountpoint "$mount_root" -plist "$bundle" 2>&1)" || {
    echo "FAIL: unable to attach read-only bundle: ${attach_plist}" >&2
    rc=1
    trap - EXIT INT TERM
    _wl_2257_cleanup
    return "$rc"
  }

  eval "$(
    printf '%s' "$attach_plist" | python3 -c '
import plistlib, shlex, sys
data = plistlib.loads(sys.stdin.buffer.read())
dev = ""
mp = ""
for item in data.get("system-entities", []):
    if not dev and item.get("dev-entry"):
        dev = item["dev-entry"]
    if item.get("mount-point"):
        mp = item["mount-point"]
print(f"attached_dev={shlex.quote(dev)}")
print(f"mounted_path={shlex.quote(mp)}")
'
  )"

  local target_dir="${mounted_path:-$mount_root}"

  if (( $# > 0 )); then
    (
      cd "$target_dir" || exit 1
      "$@"
    )
    rc=$?
  else
    find "$target_dir" -maxdepth 3 -ls
    rc=$?
  fi

  python3 - "$bundle" "$target_dir" "$rc" "$ledger" <<'PY'
import datetime, json, os, sys
bundle, target_dir, rc, ledger = sys.argv[1:5]
entry = {
    "ts_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
    "bundle": bundle,
    "mode": "read-only",
    "exit_code": int(rc),
    "status": "OK" if int(rc) == 0 else "FAILED",
}
try:
    with open(ledger, "a", encoding="utf-8") as fh:
        fh.write(json.dumps(entry, sort_keys=True) + "\n")
except OSError:
    pass
PY

  trap - EXIT INT TERM
  _wl_2257_cleanup
  return "$rc"
}
# <<< WL_COMPLIANCE_2257_AUDIT <<<
