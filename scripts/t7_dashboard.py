#!/usr/init/env python3
import hashlib
import json
import os
import shutil
import sys
from datetime import UTC, datetime


def get_active_runtime_root():
    # Respect explicit environment variable override passed from CLI or shell
    env_root = os.environ.get("WONDERLAND_RUNTIME_ROOT")
    if env_root:
        return env_root

    candidates = ["/Volumes/WonderlandRuntime", "/Volumes/T7_VAULT_HOT"]
    for path in candidates:
        if os.path.ismount(path) or os.path.exists(os.path.join(path, "disk.img")):
            return path
    return candidates[0]  # Default fallback


RUNTIME_ROOT = get_active_runtime_root()
DISK_IMG = os.path.join(RUNTIME_ROOT, "disk.img")
MANIFEST_PATH = os.path.join(RUNTIME_ROOT, "manifests", "state.sha256")
PASSPORT_PATH = os.path.join(RUNTIME_ROOT, "config", "passport.json")
WAL_DIR = os.path.join(RUNTIME_ROOT, "overlay", "wal")
PROVENANCE_LOG = os.path.join(RUNTIME_ROOT, "manifests", "provenance.log")


def clear_screen():
    sys.stdout.write("\033[H\033[J")
    sys.stdout.flush()


def compute_sha256(filepath):
    hasher = hashlib.sha256()
    if not os.path.exists(filepath):
        return "NOT FOUND"
    with open(filepath, "rb") as f:
        while chunk := f.read(8192):
            hasher.update(chunk)
    return hasher.hexdigest()


def get_mount_stats():
    if not os.path.ismount(RUNTIME_ROOT) and not os.path.exists(RUNTIME_ROOT):
        return {"status": "UNMOUNTED / MISSING", "total": 0, "used": 0, "free": 0, "percent": 0}

    try:
        total, used, free = shutil.disk_usage(RUNTIME_ROOT)
        percent = (used / total) * 100 if total > 0 else 0
        return {
            "status": "MOUNTED (RW)",
            "total": f"{total / (1024**3):.2f} GB",
            "used": f"{used / (1024**3):.2f} GB",
            "free": f"{free / (1024**3):.2f} GB",
            "percent": f"{percent:.1f}%",
        }
    except Exception:
        return {
            "status": "ERROR / UNAVAILABLE",
            "total": "0 GB",
            "used": "0 GB",
            "free": "0 GB",
            "percent": "0%",
        }


def get_wal_status():
    if not os.path.exists(WAL_DIR):
        return "0 frames (Clean)"
    try:
        files = [f for f in os.listdir(WAL_DIR) if not f.startswith(".")]
        count = len(files)
        if count == 0:
            return "0 frames (Clean)"
        return f"{count} uncommitted frame(s) [WARNING]"
    except Exception:
        return "Unable to read WAL directory."


def get_passport_info():
    if not os.path.exists(PASSPORT_PATH):
        return "Missing / Unsealed"
    try:
        with open(PASSPORT_PATH) as f:
            data = json.load(f)
            payload = data.get("payload", {})
            return f"Node: {payload.get('node_id')} | Namespace: {payload.get('namespace')}"
    except Exception:
        return "Malformed Passport"


def get_latest_provenance():
    if not os.path.exists(PROVENANCE_LOG):
        return "No attestations recorded."
    try:
        with open(PROVENANCE_LOG) as f:
            lines = f.readlines()
            if not lines:
                return "Empty log."
            last = json.loads(lines[-1].strip())
            return f"[{last.get('timestamp')}] {last.get('event')} -> Spark: {last.get('spark_id')}"
    except Exception:
        return "Unreadable log format."


def render_dashboard():
    clear_screen()
    mount = get_mount_stats()
    now_utc = datetime.now(UTC).isoformat()

    output = []
    output.append("=" * 70)
    output.append("  WONDERLAND T7 RUNTIME & SPARK TELEMETRY DASHBOARD")
    output.append(f"  Timestamp: {now_utc}")
    output.append("=" * 70)

    output.append("\n[+] STORAGE MOUNT STATUS")
    output.append(f"    Path:   {RUNTIME_ROOT}")
    output.append(f"    State:  {mount['status']}")
    if "MOUNTED" in mount["status"]:
        output.append(
            f"    Space:  Total: {mount['total']} | Used: {mount['used']} ({mount['percent']}) | Free: {mount['free']}"
        )

    output.append("\n[+] CORE RUNTIME INTEGRITY")
    output.append(
        f"    Virtual Disk (disk.img): {'PRESENT' if os.path.exists(DISK_IMG) else 'MISSING'}"
    )
    output.append(f"    Disk SHA-256 Digest:     {compute_sha256(DISK_IMG)[:16]}...")

    if os.path.exists(MANIFEST_PATH):
        with open(MANIFEST_PATH) as f:
            recorded = f.read().strip()
        output.append(f"    Recorded Manifest:       {recorded[:16]}...")
    else:
        output.append("    Recorded Manifest:       None found.")

    output.append("\n[+] SHADOW-LOG WAL & PASSPORT")
    output.append(f"    WAL Ring Buffer State:   {get_wal_status()}")
    output.append(f"    Crystal Passport Status: {get_passport_info()}")

    output.append("\n[+] LATEST PROVENANCE ATTESTATION")
    output.append(f"    {get_latest_provenance()}")

    output.append("\n" + "=" * 70)
    output.append(" Controls: [R] Refresh  |  [Q] Quit")
    output.append("=" * 70)

    sys.stdout.write("\n".join(output) + "\n")
    sys.stdout.flush()


def main():
    import select
    import termios
    import tty

    fd = sys.stdin.fileno()
    old_settings = termios.tcgetattr(fd)

    try:
        tty.setcbreak(fd)
        while True:
            render_dashboard()
            rlist, _, _ = select.select([sys.stdin], [], [], 2.0)
            if rlist:
                key = sys.stdin.read(1)
                if key.lower() == "q":
                    sys.stdout.write("\n[*] Exiting dashboard.\n")
                    break
                elif key.lower() == "r":
                    continue
    finally:
        termios.tcsetattr(fd, termios.TCSADRAIN, old_settings)


if __name__ == "__main__":
    main()
