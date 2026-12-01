#!/usr/bin/env zsh
# ==============================================================================
# WONDERLAND PLATFORM — Spark Provisioning & Rootfs Mounting
# Unpacks the wonderland-slim rootfs tarball and configures Spark instance execution.
# ==============================================================================

set -euo pipefail

SPARK_ID="${1:-}"
if [[ -z "${SPARK_ID}" ]]; then
    echo "[ERROR] Usage: $0 <spark-id>" >&2
    exit 1
fi

WORKSPACE_ROOT="${WORKSPACE_ROOT:-/Users/wonderland/Wonderland}"
IMAGE_ARCHIVE="${WORKSPACE_ROOT}/artifacts/images/wonderland-slim-trixie.tar.gz"
SPARKS_BASE="/var/lib/wonderland/sparks"
SPARK_DIR="${SPARKS_BASE}/${SPARK_ID}"
ROOTFS_DIR="${SPARK_DIR}/rootfs"
CRYSTAL_MOUNT="${SPARK_DIR}/crystals"

echo "[FORGE] Initializing Spark instance: ${SPARK_ID}"

# 1. Preflight checks
if [[ ! -f "${IMAGE_ARCHIVE}" ]]; then
    echo "[ERROR] Rootfs archive not found at ${IMAGE_ARCHIVE}. Run 'make export' first." >&2
    exit 1
fi

# 2. Establish isolated directory structures
echo "[FORGE] Creating Spark isolation directories under ${SPARK_DIR}..."
sudo mkdir -p "${ROOTFS_DIR}" "${CRYSTAL_MOUNT}"

# 3. Unpack wonderland-slim rootfs archive
echo "[FORGE] Unpacking wonderland-slim rootfs..."
sudo tar -xzf "${IMAGE_ARCHIVE}" -C "${ROOTFS_DIR}"

# 4. Bind persistent Crystal storage mount into Spark environment
echo "[FORGE] Binding Crystal durable memory partitions..."
sudo mkdir -p "${ROOTFS_DIR}/var/lib/wonderland/crystals"
# Example bind mount for runtime state persistence
if [[ ! -d "${ROOTFS_DIR}/var/lib/wonderland/crystals" ]]; then
    sudo mount --bind "${CRYSTAL_MOUNT}" "${ROOTFS_DIR}/var/lib/wonderland/crystals"
fi

echo "[SUCCESS] Spark instance ${SPARK_ID} provisioned at ${SPARK_DIR}"
