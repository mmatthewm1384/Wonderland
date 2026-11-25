#!/usr/bin/env python3
"""
Wonderland Platform — Spark Runtime Audit Utility
Located at: wonderland/validation/audit_spark.py

Inspects execution context, Veil isolation boundaries, capabilities,
and user privileges inside a spawned Spark guest or host environment.
"""

import json
import os
import pwd
import sys
import platform
from pathlib import Path


# Standard Linux POSIX capability mappings (Kernel 6.x / Debian Trixie baseline)
CAPABILITIES = {
    0: "CAP_CHOWN",
    1: "CAP_DAC_OVERRIDE",
    2: "CAP_DAC_READ_SEARCH",
    3: "CAP_FOWNER",
    4: "CAP_FSETID",
    5: "CAP_KILL",
    6: "CAP_SETGID",
    7: "CAP_SETUID",
    8: "CAP_SETPCAP",
    9: "CAP_LINUX_IMMUTABLE",
    10: "CAP_NET_BIND_SERVICE",
    11: "CAP_NET_BROADCAST",
    12: "CAP_NET_ADMIN",
    13: "CAP_NET_RAW",
    14: "CAP_IPC_LOCK",
    15: "CAP_IPC_OWNER",
    16: "CAP_SYS_MODULE",
    17: "CAP_SYS_RAWIO",
    18: "CAP_SYS_CHROOT",
    19: "CAP_SYS_PTRACE",
    20: "CAP_SYS_PACCT",
    21: "CAP_SYS_ADMIN",
    22: "CAP_SYS_BOOT",
    23: "CAP_SYS_NICE",
    24: "CAP_SYS_RESOURCE",
    25: "CAP_SYS_TIME",
    26: "CAP_SYS_TTY_CONFIG",
    27: "CAP_MKNOD",
    28: "CAP_LEASE",
    29: "CAP_AUDIT_WRITE",
    30: "CAP_AUDIT_CONTROL",
    31: "CAP_SETFCAP",
    32: "CAP_MAC_OVERRIDE",
    33: "CAP_MAC_ADMIN",
    34: "CAP_SYSLOG",
    35: "CAP_WAKE_ALARM",
    36: "CAP_BLOCK_SUSPEND",
    37: "CAP_AUDIT_READ",
    38: "CAP_PERFMON",
    39: "CAP_BPF",
    40: "CAP_CHECKPOINT_RESTORE"
}


def decode_cap_mask(hex_mask: str) -> list[str]:
    """Decode a hexadecimal capability bitmask (e.g. from CapBnd) into active capability names."""
    try:
        mask_int = int(hex_mask.strip(), 16)
    except (ValueError, TypeError):
        return []

    active_caps = []
    for bit, cap_name in CAPABILITIES.items():
        if (mask_int & (1 << bit)):
            active_caps.append(cap_name)
    return active_caps


def get_process_status():
    """Parse /proc/self/status for security-relevant flags if available."""
    status = {}
    proc_status_path = Path("/proc/self/status")
    if not proc_status_path.exists():
        status["error"] = "Not running on a Linux environment with /proc available."
        return status

    try:
        with open(proc_status_path, "r", encoding="utf-8") as f:
            for line in f:
                parts = line.split(":", 1)
                if len(parts) == 2:
                    status[parts[0].strip()] = parts[1].strip()
    except Exception as e:
        status["error"] = f"Failed to read /proc/self/status: {e}"
    return status


def audit_spark():
    is_linux = platform.system() == "Linux"
    timestamp_cmd = "date -u +'%Y-%m-%dT%H:%M:%SZ'"
    timestamp = os.popen(timestamp_cmd).read().strip() if is_linux else "2026-11-18T15:30:00Z"

    audit_report = {
        "spark_id": os.environ.get("WONDERLAND_SPARK_ID", "spark-trixie-01"),
        "timestamp_utc": timestamp,
        "checks": {},
    }

    # 1. User & Privilege Check
    try:
        uid = os.getuid()
        gid = os.getgid()
        username = pwd.getpwuid(uid).pw_name
        is_root = uid == 0

        audit_report["checks"]["user_privilege"] = {
            "status": "FAIL" if is_root else "PASS",
            "uid": uid,
            "gid": gid,
            "username": username,
            "message": "Running as root is restricted for standard Sparks."
            if is_root
            else "Running safely as non-root user.",
        }
    except Exception as e:
        audit_report["checks"]["user_privilege"] = {"status": "ERROR", "message": str(e)}

    # 2. Environment & Context Check
    audit_report["checks"]["environment_context"] = {
        "status": "PASS" if os.environ.get("WONDERLAND_HOME") else "WARN",
        "wonderland_home": os.environ.get("WONDERLAND_HOME", "Not set"),
        "path": os.environ.get("PATH", ""),
    }

    # 3. Kernel & Capability Bounding Set Inspection with Decoding
    proc_status = get_process_status()
    cap_bnd_hex = proc_status.get("CapBnd", "")

    if cap_bnd_hex and not cap_bnd_hex.startswith("N/A"):
        decoded_caps = decode_cap_mask(cap_bnd_hex)
        audit_report["checks"]["capabilities"] = {
            "status": "PASS",
            "cap_bnd_hex": cap_bnd_hex,
            "active_capabilities": decoded_caps,
            "count": len(decoded_caps),
            "message": f"Successfully decoded {len(decoded_caps)} active bounding capabilities."
        }
    else:
        audit_report["checks"]["capabilities"] = {
            "status": "INFO",
            "cap_bnd": cap_bnd_hex or "N/A (Non-Linux Host)",
            "active_capabilities": [],
            "message": "Capability bounding set inspection skipped (non-Linux host environment)."
        }

    # 4. Storage & Mount Inspection
    mounts = []
    mounts_path = Path("/proc/mounts")
    if mounts_path.exists():
        try:
            with open(mounts_path, "r", encoding="utf-8") as f:
                for line in f:
                    if "/opt/wonderland" in line or "/var/lib/wonderland" in line or "crystal" in line:
                        mounts.append(line.strip())
            audit_report["checks"]["mounts"] = {
                "status": "PASS" if mounts else "INFO",
                "active_mounts": mounts,
                "message": "Mount table inspected successfully."
            }
        except Exception as e:
            audit_report["checks"]["mounts"] = {"status": "ERROR", "message": str(e)}
    else:
        audit_report["checks"]["mounts"] = {
            "status": "INFO",
            "active_mounts": [],
            "message": "/proc/mounts unavailable (running on non-Linux host environment)."
        }

    return audit_report


def main():
    report = audit_spark()
    
    # Emit ONLY valid JSON to stdout for consumer parsing
    print(json.dumps(report, indent=2))

    # Route all status logging and failure notifications to sys.stderr
    if report["checks"].get("user_privilege", {}).get("status") == "FAIL":
        print("[AUDIT ERROR] Spark is executing as root! Veil boundary violated.", file=sys.stderr)
        sys.exit(1)

    print("[AUDIT PASS] Spark runtime audit completed successfully.", file=sys.stderr)


if __name__ == "__main__":
    main()
