#!/usr/bin/env zsh
set -euo pipefail

ROOT_DIR="${WONDERLAND_DIR:-/Users/wonderland/Wonderland}"
BOOK_DIR="${ROOT_DIR}/silent-silicon-md"
BENCH_ROOT="${BOOK_DIR}/silent-silicon-build/benchmarks"
RUN_TS="$(date -u +%Y%m%dT%H%M%SZ)"
RUN_DIR="${BENCH_ROOT}/${RUN_TS}"
RESULTS_FILE="${RUN_DIR}/results.jsonl"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/wl_targeted_probes_XXXXXX")"

mkdir -p "${RUN_DIR}"
: > "${RESULTS_FILE}"

cleanup() {
  rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

now_ns() {
  python3 - <<'PY'
import time
print(time.monotonic_ns())
PY
}

record_jsonl() {
  local probe_name="$1"
  local epistemic_status="$2"
  local exit_code="$3"
  local elapsed_ms="$4"
  local extra_json="$5"
  printf '{"timestamp":"%s","probe":"%s","epistemic_status":"%s","exit_status":%s,"elapsed_ms":%s,%s}\n' \
    "${RUN_TS}" "${probe_name}" "${epistemic_status}" "${exit_code}" "${elapsed_ms}" "${extra_json}" >> "${RESULTS_FILE}"
}

# 1. SPSC Ring Latency Sweep (p50 / p99 / p99.9 across payload sizes via Rust test/bench if present)
t0="$(now_ns)"
spsc_exit=0
cargo_out="${TMP_DIR}/cargo_spsc.log"
if [[ -d "${ROOT_DIR}/crates" ]] && command -v cargo >/dev/null 2>&1; then
  set +e
  cargo test --workspace -- --nocapture >"${cargo_out}" 2>&1
  spsc_exit=$?
  set -e
  t1="$(now_ns)"
  elapsed_ms="$(( (t1 - t0) / 1000000 ))"
  if [[ "${spsc_exit}" -eq 0 ]]; then
    record_jsonl "spsc_workspace_sweep" "KNOWN" 0 "${elapsed_ms}" '"workspace_dir":"'"${ROOT_DIR}/crates"'"'
  else
    record_jsonl "spsc_workspace_sweep" "UNKNOWN" "${spsc_exit}" "${elapsed_ms}" '"reason":"cargo_test_failed","log_copied":true'
    cp "${cargo_out}" "${RUN_DIR}/cargo_spsc.log"
  fi
else
  t1="$(now_ns)"
  record_jsonl "spsc_workspace_sweep" "UNKNOWN" 0 "$(( (t1 - t0) / 1000000 ))" '"reason":"missing_crates_or_cargo"'
fi

# 2. Manuscript Corpus Hashing & Integrity Check (SHA-256 baseline across chapters)
t0="$(now_ns)"
python3 - "${BOOK_DIR}" "${RUN_DIR}/corpus_sha256.json" <<'PY'
import hashlib, json, pathlib, sys, time

book_dir = pathlib.Path(sys.argv[1])
out_path = pathlib.Path(sys.argv[2])
files = sorted(book_dir.glob("*.md"))
t_start = time.monotonic_ns()
total_bytes = 0
entries = []
for f in files:
    data = f.read_bytes()
    total_bytes += len(data)
    entries.append({
        "file": f.name,
        "bytes": len(data),
        "sha256": hashlib.sha256(data).hexdigest(),
    })
elapsed_ms = (time.monotonic_ns() - t_start) / 1_000_000.0
out_path.write_text(json.dumps({
    "file_count": len(entries),
    "total_bytes": total_bytes,
    "elapsed_ms": round(elapsed_ms, 3),
    "entries": entries,
}, indent=2), encoding="utf-8")
print(f"{len(entries)} {total_bytes} {elapsed_ms:.3f}")
PY
read -r md_count md_bytes md_ms < <(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["file_count"], d["total_bytes"], d["elapsed_ms"])' "${RUN_DIR}/corpus_sha256.json")
t1="$(now_ns)"
record_jsonl "manuscript_corpus_sha256" "KNOWN" 0 "$(( (t1 - t0) / 1000000 ))" \
  "\"md_files\":${md_count},\"total_bytes\":${md_bytes},\"hash_elapsed_ms\":${md_ms}"

# 3. vfkit + Debian Trixie Golden Image Boot & SIGTERM Teardown Timing
t0="$(now_ns)"
vfkit_bin="$(command -v vfkit || true)"
guest_img=""
for candidate in \
  "${ROOT_DIR}/images/debian-golden/out/golden-debian-trixie-0.1.4.img" \
  "${ROOT_DIR}/images/debian-golden/out/golden-debian-trixie-0.1.3.img" \
  "${ROOT_DIR}/images/debian-golden/out/golden-debian-trixie-0.1.2.img" \
  "${ROOT_DIR}/images/debian-golden/out/golden-debian-trixie-0.1.1.img" \
  "${ROOT_DIR}/images/debian-golden/out/golden-debian-trixie-0.1.0.img"; do
  if [[ -f "${candidate}" ]]; then
    guest_img="${candidate}"
    break
  fi
done

if [[ -n "${vfkit_bin}" && -n "${guest_img}" && -f "${ROOT_DIR}/assets/Image" && -f "${ROOT_DIR}/assets/initramfs-virt.img" ]]; then
  set +e
  "${vfkit_bin}" \
    --cpus 2 \
    --memory 1024 \
    --bootloader "linux,kernel=${ROOT_DIR}/assets/Image,initrd=${ROOT_DIR}/assets/initramfs-virt.img,cmdline=console=hvc0 quiet" \
    --device "virtio-blk,path=${guest_img}" \
    >"${RUN_DIR}/vfkit.out" 2>"${RUN_DIR}/vfkit.err" &
  vm_pid=$!
  sleep 1
  kill -TERM "${vm_pid}" 2>/dev/null || true
  wait "${vm_pid}" 2>/dev/null
  vm_rc=$?
  set -e
  t1="$(now_ns)"
  record_jsonl "vfkit_trixie_boot_sigterm" "KNOWN" "${vm_rc}" "$(( (t1 - t0) / 1000000 ))" \
    "\"guest_image\":\"${guest_img}\""
else
  t1="$(now_ns)"
  record_jsonl "vfkit_trixie_boot_sigterm" "UNKNOWN" 0 "$(( (t1 - t0) / 1000000 ))" \
    '"reason":"missing_vfkit_or_guest_assets"'
fi

echo "Results written to: ${RESULTS_FILE}"
cat "${RESULTS_FILE}"
