#!/usr/bin/env zsh
# ==============================================================================
# WONDERLAND PLATFORM — Drop-in Spark RootFS Injection Script (macOS / User-Space)
# ==============================================================================
set -euo pipefail

WORKSPACE_ROOT="/Users/Wonderland/wonderland"
INPUT_TAR="${WORKSPACE_ROOT}/artifacts/images/wonderland-slim-trixie.tar.gz"
WORK_DIR="${WORKSPACE_ROOT}/build/rootfs_extract"
OUTPUT_TAR="${WORKSPACE_ROOT}/artifacts/images/wonderland-spark-${1:-default}.tar.gz"

SPARK_ID="${1:-spark-default-$(date +%s)}"
SPARK_ROLE="${2:-compute}"

echo "[FORGE] Starting drop-in rootfs injection for Spark ID: ${SPARK_ID} (${SPARK_ROLE})..."

if [[ ! -f "${INPUT_TAR}" ]]; then
    echo "[ERROR] RootFS tarball not found at ${INPUT_TAR}. Run 'make build export' first." >&2
    exit 1
fi

# 1. Clean and prepare working directory
rm -rf "${WORK_DIR}"
mkdir -p "${WORK_DIR}"

echo "[FORGE] Extracting rootfs tarball..."
tar -xzf "${INPUT_TAR}" -C "${WORK_DIR}"

echo "[FORGE] Injecting drop-in configuration..."

# 2. Inject Spark environment file
install -d -m 0755 "${WORK_DIR}/etc/wonderland"
cat << EOF > "${WORK_DIR}/etc/wonderland/spark.env"
WONDERLAND_SPARK_ID=${SPARK_ID}
WONDERLAND_SPARK_ROLE=${SPARK_ROLE}
WONDERLAND_MESH_ENABLED=true
AURA_PRIMARY_ACCENT="#B00040"
EOF

# 3. Ensure entrypoint is executable
if [[ -f "${WORK_DIR}/opt/wonderland/entrypoint.sh" ]]; then
    chmod +x "${WORK_DIR}/opt/wonderland/entrypoint.sh"
fi

# 4. Repackage into a new drop-in rootfs archive
mkdir -p "$(dirname "${OUTPUT_TAR}")"
echo "[FORGE] Repackaging rootfs archive..."
(cd "${WORK_DIR}" && tar -czf "${OUTPUT_TAR}" .)

# Cleanup working directory
rm -rf "${WORK_DIR}"

echo "[PASS] Drop-in injection complete. Spark rootfs ready at:"
echo "       ${OUTPUT_TAR}"
