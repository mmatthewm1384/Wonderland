#!/usr/bin/env zsh
set -euo pipefail

ROOT_DIR="${WONDERLAND_DIR:-/Users/wonderland/Wonderland}"
BOOK_DIR="${ROOT_DIR}/silent-silicon-md"
BENCH_ROOT="${BOOK_DIR}/silent-silicon-build/benchmarks"
RUN_TS="$(date -u +%Y%m%dT%H%M%SZ)"
RUN_DIR="${BENCH_ROOT}/${RUN_TS}"
RESULTS_FILE="${RUN_DIR}/results.jsonl"
tmp_base="${TMPDIR:-/tmp}"; tmp_base="${tmp_base%/}"; TMP_DIR="$(mktemp -d "${tmp_base}/wl_unknown_suite_XXXXXX")"

mkdir -p "${RUN_DIR}"
: > "${RESULTS_FILE}"

VM_PID=""

cleanup() {
  if [[ -n "${VM_PID}" ]]; then
    kill -TERM "${VM_PID}" 2>/dev/null || true
    wait "${VM_PID}" 2>/dev/null || true
  fi
  rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

now_ns() {
  python3 -c 'import time; print(time.monotonic_ns())'
}

append_jsonl() {
  local probe_name="$1"
  local epistemic_status="$2"
  local exit_code="$3"
  local elapsed_ms="$4"
  local detail_json="$5"
  printf '{"timestamp":"%s","probe":"%s","epistemic_status":"%s","exit_status":%s,"elapsed_ms":%s,%s}\n' \
    "${RUN_TS}" "${probe_name}" "${epistemic_status}" "${exit_code}" "${elapsed_ms}" "${detail_json}" >> "${RESULTS_FILE}"
}

t0="$(now_ns)"
b3_bin="$(command -v b3sum || true)"
dag_rc=0
python3 - "${BOOK_DIR}" "${RUN_DIR}/merkle_dag_audit.json" "${b3_bin}" <<'PY' || dag_rc=$?
import hashlib, json, pathlib, subprocess, sys, time

book_dir = pathlib.Path(sys.argv[1])
out_path = pathlib.Path(sys.argv[2])
b3_bin = sys.argv[3]

files = sorted(p for p in book_dir.rglob("*.md") if ".archive" not in str(p))
t_start = time.monotonic_ns()

prev_node_digest = "0" * 64
total_bytes = 0
nodes = []
hasher_mode = "blake3_cli" if b3_bin else "sha256_stdlib"

for idx, path in enumerate(files):
    raw = path.read_bytes()
    total_bytes += len(raw)
    if b3_bin:
        res = subprocess.run([b3_bin, "--no-names", str(path)], capture_output=True, text=True, check=True)
        leaf_digest = res.stdout.strip()
        node_payload = f"{idx}:{path.relative_to(book_dir)}:{leaf_digest}:{prev_node_digest}".encode("utf-8")
        res_node = subprocess.run([b3_bin, "--no-names"], input=node_payload, capture_output=True, check=True)
        node_digest = res_node.stdout.decode("utf-8").strip()
    else:
        leaf_digest = hashlib.sha256(raw).hexdigest()
        node_payload = f"{idx}:{path.relative_to(book_dir)}:{leaf_digest}:{prev_node_digest}".encode("utf-8")
        node_digest = hashlib.sha256(node_payload).hexdigest()

    nodes.append({
        "index": idx,
        "path": str(path.relative_to(book_dir)),
        "bytes": len(raw),
        "leaf_digest": leaf_digest,
        "parent_digest": prev_node_digest,
        "node_digest": node_digest,
    })
    prev_node_digest = node_digest

build_ms = (time.monotonic_ns() - t_start) / 1_000_000.0

t_verify = time.monotonic_ns()
expected_parent = "0" * 64
for n in nodes:
    assert n["parent_digest"] == expected_parent, f"Lineage break at {n['path']}"
    expected_parent = n["node_digest"]
verify_ms = (time.monotonic_ns() - t_verify) / 1_000_000.0

mib = total_bytes / (1024 * 1024)
mib_s = (mib / (build_ms / 1000.0)) if build_ms > 0 else 0.0

summary = {
    "hasher_mode": hasher_mode,
    "file_count": len(nodes),
    "total_bytes": total_bytes,
    "build_ms": round(build_ms, 3),
    "verify_ms": round(verify_ms, 3),
    "throughput_mib_s": round(mib_s, 2),
    "dag_tip": prev_node_digest,
    "nodes": nodes,
}
out_path.write_text(json.dumps(summary, indent=2), encoding="utf-8")
PY
t1="$(now_ns)"

if [[ "${dag_rc}" -eq 0 && -f "${RUN_DIR}/merkle_dag_audit.json" ]]; then
  meta_json="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(json.dumps({"hasher_mode":d["hasher_mode"],"file_count":d["file_count"],"total_bytes":d["total_bytes"],"build_ms":d["build_ms"],"verify_ms":d["verify_ms"],"throughput_mib_s":d["throughput_mib_s"],"dag_tip":d["dag_tip"]})[1:-1])' "${RUN_DIR}/merkle_dag_audit.json")"
  append_jsonl "merkle_dag_corpus_lineage" "KNOWN" 0 "$(( (t1 - t0) / 1000000 ))" "${meta_json}"
else
  append_jsonl "merkle_dag_corpus_lineage" "UNKNOWN" "${dag_rc}" "$(( (t1 - t0) / 1000000 ))" '"reason":"merkle_dag_script_failed"'
fi

SPSC_SRC="${TMP_DIR}/spsc_sweep.rs"
SPSC_BIN="${TMP_DIR}/spsc_sweep"
cat <<'RS' > "${SPSC_SRC}"
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Arc;
use std::thread;
use std::time::Instant;

struct SpscRing {
    buf: Box<[u8]>,
    capacity: usize,
    slot_size: usize,
    head: AtomicUsize,
    tail: AtomicUsize,
}

unsafe impl Sync for SpscRing {}

impl SpscRing {
    fn new(capacity: usize, slot_size: usize) -> Self {
        Self {
            buf: vec![0u8; capacity * slot_size].into_boxed_slice(),
            capacity,
            slot_size,
            head: AtomicUsize::new(0),
            tail: AtomicUsize::new(0),
        }
    }

    #[inline]
    fn try_push(&self, payload: &[u8]) -> bool {
        let head = self.head.load(Ordering::Relaxed);
        let tail = self.tail.load(Ordering::Acquire);
        if head.wrapping_sub(tail) >= self.capacity {
            return false;
        }
        let idx = (head % self.capacity) * self.slot_size;
        unsafe {
            let dst = self.buf.as_ptr().add(idx) as *mut u8;
            std::ptr::copy_nonoverlapping(payload.as_ptr(), dst, self.slot_size);
        }
        self.head.store(head.wrapping_add(1), Ordering::Release);
        true
    }

    #[inline]
    fn try_pop(&self, out: &mut [u8]) -> bool {
        let tail = self.tail.load(Ordering::Relaxed);
        let head = self.head.load(Ordering::Acquire);
        if tail == head {
            return false;
        }
        let idx = (tail % self.capacity) * self.slot_size;
        unsafe {
            let src = self.buf.as_ptr().add(idx);
            std::ptr::copy_nonoverlapping(src, out.as_mut_ptr(), self.slot_size);
        }
        self.tail.store(tail.wrapping_add(1), Ordering::Release);
        true
    }
}

fn bench_config(capacity: usize, slot_size: usize, iters: usize) -> (f64, f64, f64) {
    let ring = Arc::new(SpscRing::new(capacity, slot_size));
    let ring_cons = Arc::clone(&ring);

    let cons = thread::spawn(move || {
        let mut recv_buf = vec![0u8; slot_size];
        let mut count = 0usize;
        while count < iters {
            if ring_cons.try_pop(&mut recv_buf) {
                std::hint::black_box(&recv_buf);
                count += 1;
            } else {
                std::hint::spin_loop();
            }
        }
    });

    let send_buf = vec![0xA5u8; slot_size];
    let mut samples_ns = Vec::with_capacity(iters);

    for _ in 0..iters {
        let t0 = Instant::now();
        while !ring.try_push(&send_buf) {
            std::hint::spin_loop();
        }
        samples_ns.push(t0.elapsed().as_nanos() as u64);
    }

    cons.join().unwrap();
    samples_ns.sort_unstable();

    let p50 = samples_ns[(iters * 50) / 100] as f64 / 1000.0;
    let p99 = samples_ns[(iters * 99) / 100] as f64 / 1000.0;
    let p999 = samples_ns[(iters * 999) / 1000] as f64 / 1000.0;
    (p50, p99, p999)
}

fn main() {
    let configs = [
        (256usize, 64usize, 25_000usize),
        (1024, 512, 25_000),
        (1024, 4096, 25_000),
        (4096, 65536, 10_000),
    ];
    print!("[");
    for (i, (cap, slot, iters)) in configs.iter().enumerate() {
        let (p50, p99, p999) = bench_config(*cap, *slot, *iters);
        if i > 0 {
            print!(",");
        }
        print!(
            "{{\"slots\":{},\"payload_bytes\":{},\"iters\":{},\"p50_us\":{:.3},\"p99_us\":{:.3},\"p999_us\":{:.3}}}",
            cap, slot, iters, p50, p99, p999
        );
    }
    println!("]");
}
RS

t0="$(now_ns)"
if command -v rustc >/dev/null 2>&1; then
  rustc -O "${SPSC_SRC}" -o "${SPSC_BIN}"
  spsc_json="$("${SPSC_BIN}")"
  t1="$(now_ns)"
  printf '%s\n' "${spsc_json}" > "${RUN_DIR}/spsc_scaling.json"
  append_jsonl "spsc_arm64_tail_scaling" "KNOWN" 0 "$(( (t1 - t0) / 1000000 ))" "\"matrix\":${spsc_json}"
else
  t1="$(now_ns)"
  append_jsonl "spsc_arm64_tail_scaling" "UNKNOWN" 0 "$(( (t1 - t0) / 1000000 ))" '"reason":"rustc_not_found"'
fi

t0="$(now_ns)"
vfkit_bin="$(command -v vfkit || true)"
kernel_img="${ROOT_DIR}/assets/Image"
initrd_img="${ROOT_DIR}/assets/initramfs-virt.img"
guest_img=""
for _img_cand in \
  "${ROOT_DIR}/images/debian-golden/out/golden-debian-trixie-0.1.4.img" \
  "${ROOT_DIR}/images/debian-golden/out/golden-debian-trixie-0.1.3.img" \
  "${ROOT_DIR}/images/debian-golden/out/golden-debian-trixie-0.1.2.img"; do
  if [[ -f "${_img_cand}" ]]; then
    guest_img="${_img_cand}"
    break
  fi
done
vsock_sock="${TMP_DIR}/wl_probe.vsock"
share_dir="${TMP_DIR}/wl_virtiofs"
mkdir -p "${share_dir}"

if [[ -n "${vfkit_bin}" && -f "${kernel_img}" && -f "${initrd_img}" && -f "${guest_img}" ]]; then
  dd if=/dev/urandom of="${share_dir}/host_probe_16m.bin" bs=1m count=16 status=none
  "${vfkit_bin}" \
    --cpus 2 \
    --memory 1024 \
    --bootloader "linux,kernel=${kernel_img},initrd=${initrd_img},cmdline=console=hvc0 quiet" \
    --device "virtio-blk,path=${guest_img}" \
    --device "virtio-fs,sharedDir=${share_dir},mountTag=wlshare" \
    --device "virtio-vsock,port=1024,socketURL=${vsock_sock},listen" \
    >"${RUN_DIR}/vfkit_transport.out" 2>"${RUN_DIR}/vfkit_transport.err" &
  VM_PID=$!

  sock_ready=false
  sock_poll_t0="$(now_ns)"
  sock_ready_elapsed_ms=0
  for _ in {1..100}; do
    if [[ -S "${vsock_sock}" ]]; then
      sock_ready=true
      break
    fi
    sleep 0.1
  done
  sock_ready_elapsed_ms="$(( ($(now_ns) - sock_poll_t0) / 1000000 ))"

  vfkit_pid_alive=false
  if [[ -n "${VM_PID:-}" ]] && kill -0 "${VM_PID}" 2>/dev/null; then
    vfkit_pid_alive=true
  fi

  rtt_rc=1
  rtt_json='"reason":"vsock_socket_not_bound_or_guest_listener_inactive"'
  if [[ "${sock_ready}" == "true" || "${vfkit_pid_alive}" == "true" ]]; then
    set +e
    rtt_out="$(python3 - "${vsock_sock}" "${vfkit_pid_alive}" "${sock_ready}" "${sock_ready_elapsed_ms}" <<'PY'
import json, os, socket, sys, time
sock_path, pid_raw, sock_ready_raw, elapsed_raw = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
pid_alive = pid_raw == "true"
sock_ready = sock_ready_raw == "true"
sock_ready_elapsed_ms = int(elapsed_raw) if elapsed_raw.isdigit() else 0
payload = {
    "sock_ready": sock_ready,
    "sock_ready_elapsed_ms": sock_ready_elapsed_ms,
    "vfkit_pid_alive": pid_alive,
}
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.settimeout(1.5)
t0 = time.monotonic_ns()
try:
    s.connect(sock_path)
    s.sendall(b"CONNECT 1024\n")
    ack = s.recv(64)
    s.sendall(b"PING_WL_PROBE\n")
    pong = s.recv(64)
    dt_ms = (time.monotonic_ns() - t0) / 1_000_000.0
    payload.update({
        "ack": ack.decode("utf-8", "replace").strip(),
        "pong": pong.decode("utf-8", "replace").strip(),
        "rtt_ms": round(dt_ms, 3),
    })
    print(json.dumps(payload)[1:-1])
except OSError as exc:
    reason = "missing_host_unix_inode" if exc.errno == 2 else "socket_error"
    payload.update({
        "reason": reason,
        "error_class": type(exc).__name__,
        "errno": exc.errno,
        "error": str(exc),
    })
    print(json.dumps(payload)[1:-1])
    sys.exit(1)
finally:
    s.close()
PY
)"
    rtt_rc=$?
    set -e
    if [[ -n "${rtt_out}" ]]; then
      rtt_json="${rtt_out}"
    fi
  else
    vfkit_pid_alive=false
    if [[ -n "${VM_PID:-}" ]] && kill -0 "${VM_PID}" 2>/dev/null; then
      vfkit_pid_alive=true
    fi
    err_tail="$(tail -n 5 "${RUN_DIR}/vfkit_transport.err" 2>/dev/null | tr '\r\n' '  ' | sed -E 's/[[:space:]]+/ /g; s/^ //; s/ $//')"
    rtt_json="$(python3 - "${vfkit_pid_alive}" "${err_tail}" "${sock_ready_elapsed_ms}" <<'PY'
import json, sys
payload = {
    "reason": "vsock_socket_not_bound_or_guest_listener_inactive",
    "sock_ready": False,
    "sock_ready_elapsed_ms": int(sys.argv[3]) if sys.argv[3].isdigit() else 0,
    "vfkit_pid_alive": sys.argv[1] == "true",
    "vfkit_err_tail": sys.argv[2],
}
print(json.dumps(payload)[1:-1])
PY
)"
  fi

  kill -TERM "${VM_PID}" 2>/dev/null || true
  wait "${VM_PID}" 2>/dev/null || true
  VM_PID=""
  t1="$(now_ns)"

  if [[ "${rtt_rc}" -eq 0 ]]; then
    append_jsonl "virtio_vsock_active_rtt" "KNOWN" 0 "$(( (t1 - t0) / 1000000 ))" "${rtt_json}"
  else
    append_jsonl "virtio_vsock_active_rtt" "UNKNOWN" 0 "$(( (t1 - t0) / 1000000 ))" "${rtt_json}"
  fi
else
  t1="$(now_ns)"
  append_jsonl "virtio_vsock_active_rtt" "UNKNOWN" 0 "$(( (t1 - t0) / 1000000 ))" '"reason":"missing_vfkit_or_guest_image_assets"'
fi

echo "Probe results written to: ${RESULTS_FILE}"
cat "${RESULTS_FILE}"
