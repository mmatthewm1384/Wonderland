#!/usr/bin/env zsh
set -euo pipefail

ROOT_DIR="/Users/wonderland/Wonderland/silent-silicon-md"
BENCH_ROOT="${ROOT_DIR}/silent-silicon-build/benchmarks"
RUN_TS="$(date -u +%Y%m%dT%H%M%SZ)"
RUN_DIR="${BENCH_ROOT}/${RUN_TS}"
RESULTS_FILE="${RUN_DIR}/results.jsonl"

mkdir -p "${RUN_DIR}"
: > "${RESULTS_FILE}"

now_ms() {
python3 - <<'PY'
import time
print(time.monotonic_ns() // 1_000_000)
PY
}

append_record() {
local probe_name="$1"
local status_tag="$2"
local exit_status="$3"
local elapsed_ms="$4"
local detail_json="$5"
printf '{"timestamp":"%s","probe":"%s","epistemic_status":"%s","exit_status":%s,"elapsed_ms":%s,%s}\n' \
"${RUN_TS}" "${probe_name}" "${status_tag}" "${exit_status}" "${elapsed_ms}" "${detail_json}" >> "${RESULTS_FILE}"
}

# 1. Read-Only Pre-Flight Inspection
t0="$(now_ms)"
active_vfkit="$({ pgrep -fl '[/]vfkit' || true; } | wc -l | tr -d ' ')"
active_gvproxy="$({ pgrep -fl '[/]gvproxy' || true; } | wc -l | tr -d ' ')"
mount_count="$(mount | wc -l | tr -d ' ')"
t1="$(now_ms)"
append_record "readonly_host_preflight" "KNOWN" 0 "$(( t1 - t0 ))" "\"active_vfkit_procs\":${active_vfkit},\"active_gvproxy_procs\":${active_gvproxy},\"mount_entries\":${mount_count}"

# 2. vfkit Binary & Debian Trixie Guest Image Probe
t0="$(now_ms)"
vfkit_path="$(command -v vfkit || true)"
guest_img=""
for cand in \
"/Users/wonderland/Wonderland/images/debian-golden/out/golden-debian-trixie-0.1.4.img" \
"/Users/wonderland/Wonderland/images/debian-golden/out/golden-debian-trixie-0.1.3.img" \
"/Users/wonderland/Wonderland/images/debian-golden/out/golden-debian-trixie-0.1.2.img" \
"/Users/wonderland/Wonderland/images/debian-golden/out/golden-debian-trixie-0.1.1.img" \
"/Users/wonderland/Wonderland/images/debian-golden/out/golden-debian-trixie-0.1.0.img" \
"/Users/wonderland/Wonderland/images/golden-debian-trixie-0.1.0.img" \
"/Users/Wonderland/wonderland/images/golden-debian-trixie-0.1.0.img" \
"${ROOT_DIR}/images/golden-debian-trixie-0.1.0.img"; do
if [[ -f "${cand}" ]]; then
guest_img="${cand}"
break
fi
done
t1="$(now_ms)"
if [[ -n "${vfkit_path}" && -n "${guest_img}" ]]; then
append_record "vfkit_fixture_check" "KNOWN" 0 "$(( t1 - t0 ))" "\"vfkit\":\"${vfkit_path}\",\"guest_image\":\"${guest_img}\""
else
append_record "vfkit_virtio_vsock_termios_keychain_power" "UNKNOWN" 0 "$(( t1 - t0 ))" "\"reason\":\"skipped_missing_fixture\",\"vfkit_found\":$( [[ -n "${vfkit_path}" ]] && echo true || echo false ),\"guest_image_found\":$( [[ -n "${guest_img}" ]] && echo true || echo false )"
fi

# 3. Raw TTY (termios) Snapshot & Restore Probe (no-op on non-TTY pipes)
t0="$(now_ms)"
if [[ -t 0 && -t 1 ]]; then
orig_stty="$(stty -g)"
stty raw -echo
stty "${orig_stty}"
t1="$(now_ms)"
append_record "termios_raw_restore" "KNOWN" 0 "$(( t1 - t0 ))" "\"tty_device\":\"$(tty)\""
else
t1="$(now_ms)"
append_record "termios_raw_restore" "UNKNOWN" 0 "$(( t1 - t0 ))" "\"reason\":\"skipped_missing_fixture\",\"detail\":\"non_interactive_stdin_stdout\""
fi

# 4. Read-Only Keychain Check (no secret values queried)
t0="$(now_ms)"
if command -v security >/dev/null 2>&1; then
keychain_list_exit=0
security list-keychains >/dev/null 2>&1 || keychain_list_exit=$?
t1="$(now_ms)"
append_record "keychain_list_read_only" "KNOWN" "${keychain_list_exit}" "$(( t1 - t0 ))" "\"tool\":\"security\""
else
t1="$(now_ms)"
append_record "keychain_list_read_only" "UNKNOWN" 0 "$(( t1 - t0 ))" "\"reason\":\"skipped_missing_fixture\",\"detail\":\"security_not_found\""
fi

# 5. Read-Only virtio-vsock / Spark / wl CLI Presence Probe
t0="$(now_ms)"
spark_src="/Users/wonderland/Wonderland/crates/wonderland-spark/src/main.rs"
vsock_agent_src="/Users/wonderland/Wonderland/guest/wl-vsock-agent/src/main.rs"
wl_cli="/Users/wonderland/Wonderland/cli/wl.zsh"
vsock_sockets="$(find /Users/wonderland /tmp /var/tmp -maxdepth 4 -name '*vsock*' 2>/dev/null | wc -l | tr -d ' ' || true)"
t1="$(now_ms)"
if [[ -f "${spark_src}" && -f "${vsock_agent_src}" && -x "${wl_cli}" ]]; then
  append_record "virtio_vsock_runtime_probe" "KNOWN" 0 "$(( t1 - t0 ))" "\"spark_src_present\":true,\"vsock_agent_src_present\":true,\"wl_cli_executable\":true,\"vsock_socket_matches\":${vsock_sockets}"
else
  append_record "virtio_vsock_runtime_probe" "UNKNOWN" 0 "$(( t1 - t0 ))" "\"reason\":\"missing_spark_or_vsock_artifact\",\"vsock_socket_matches\":${vsock_sockets}"
fi

echo "Wrote probe collector output to: ${RESULTS_FILE}"
cat "${RESULTS_FILE}"
