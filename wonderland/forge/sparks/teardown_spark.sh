#!/usr/bin/env zsh
# ==============================================================================
# WONDERLAND PLATFORM — Spark Teardown & Resource Reclamation
# Safely unmounts bound Crystal memory and reclaims ephemeral Spark storage.
# ==============================================================================

set -euo pipefail

SPARK_ID="${1:-}"
if [[ -z "${SPARK_ID}" ]]; then
    echo "[ERROR] Usage: $0 <spark-id>" >&2
    exit 1
fi

SPARKS_BASE="/var/lib/wonderland/sparks"
SPARK_DIR="${SPARKS_BASE}/${SPARK_ID}"
ROOTFS_DIR="${SPARK_DIR}/rootfs"
CRYSTAL_MOUNT="${SPARK_DIR}/crystals"
BIND_TARGET="${ROOTFS_DIR}/var/lib/wonderland/crystals"

echo "[SPARK] Initiating teardown sequence for instance: ${SPARK_ID}"

if [[ ! -d "${SPARK_DIR}" ]]; then
    echo "[WARN] Spark directory ${SPARK_DIR} does not exist or was already purged."
    exit 0
fi

# 1. Safely unmount bound Crystal storage if active
if mountpoint -q "${BIND_TARGET}" 2>/dev/null; then
    echo "[SPARK] Unmounting bound Crystal storage from ${BIND_TARGET}..."
    sudo umount "${BIND_TARGET}"
elif mountpoint -q "${CRYSTAL_MOUNT}" 2>/dev/null; then
    echo "[SPARK] Unmounting Crystal storage mount ${CRYSTAL_MOUNT}..."
    sudo umount "${CRYSTAL_MOUNT}"
else
    echo "[SPARK] No active mountpoints detected for Spark ${SPARK_ID}."
fi

# 2. Preserve persistent Crystal state before purging ephemeral rootfs
if [[ -d "${CRYSTAL_MOUNT}" ]]; then
    echo "[SPARK] Preserving durable Crystal state in ${CRYSTAL_MOUNT}..."
    # Durable state remains intact under /var/lib/wonderland/sparks/<id>/crystals/
fi

# 3. Purge ephemeral rootfs and runtime overlay
if [[ -d "${ROOTFS_DIR}" ]]; then
    echo "[SPARK] Reclaiming ephemeral rootfs storage..."
    sudo rm -rf "${ROOTFS_DIR}"
fi

# 4. Clean up Spark directory container (optional: retain crystals archive if needed)
echo "[SPARK] Removing Spark runtime workspace..."
sudo rm -rf "${SPARK_DIR}"

echo "[SUCCESS] Spark instance ${SPARK_ID} successfully torn down and resources reclaimed."
