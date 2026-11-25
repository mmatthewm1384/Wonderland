#!/usr/bin/env zsh
# ==============================================================================
# WONDERLAND PLATFORM — Spark Micro-VM Bootstrapper
# Boots an isolated Spark instance using Apple Virtualization.Framework via vfkit
# ==============================================================================

set -euo pipefail

SPARK_ID="${1:-}"
if [[ -z "${SPARK_ID}" ]]; then
    echo "[ERROR] Usage: $0 <spark-id>" >&2
    exit 1
fi

WORKSPACE_ROOT="${WORKSPACE_ROOT:-/Users/Wonderland/wonderland}"
SPARKS_BASE="/var/lib/wonderland/sparks"
SPARK_DIR="${SPARKS_BASE}/${SPARK_ID}"
ROOTFS_DIR="${SPARK_DIR}/rootfs"

# Kernel and initrd paths (assumes standard Debian kernel in rootfs or staged separately)
KERNEL_PATH="${ROOTFS_DIR}/boot/vmlinux"
INITRD_PATH="${ROOTFS_DIR}/boot/initrd.img"

echo "[SPARK] Preparing boot sequence for instance: ${SPARK_ID}"

if [[ ! -d "${ROOTFS_DIR}" ]]; then
    echo "[ERROR] Spark rootfs at ${ROOTFS_DIR} does not exist. Run provision_spark.sh first." >&2
    exit 1
fi

# Check for vfkit availability
if ! command -v vfkit &>/dev/null; then
    echo "[ERROR] vfkit is not installed or not in PATH. Install via Homebrew: brew install vfkit" >&2
    exit 1
fi

echo "[SPARK] Launching micro-VM via vfkit..."
echo "[SPARK] CPUS: 2 | Memory: 2048MB | Rootfs: ${ROOTFS_DIR}"

# Execute vfkit with virtiofs root sharing and serial console attach
sudo vfkit \
    --cpus 2 \
    --memory 2048 \
    --bootloader linux \
        --kernel "${KERNEL_PATH}" \
        --initrd "${INITRD_PATH}" \
        --commandline "root=/dev/vda rw console=hvc0 init=/opt/wonderland/entrypoint.sh" \
    --device virtio-fs,sharedDir="${ROOTFS_DIR}",tag=rootfs \
    --device virtio-net,nat \
    --device virtio-serial \
    --log-level debug

echo "[SPARK] Micro-VM execution terminated for instance: ${SPARK_ID}"
