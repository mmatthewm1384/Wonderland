#!/usr/bin/env zsh
# ==============================================================================
# WONDERLAND PLATFORM — Crystal Commit Automation
# Commits a Spark staging directory to persistent Crystal memory with SHA-256
# cryptographic hashing and provenance manifest generation.
# ==============================================================================

set -euo pipefail

SPARK_ID="${1:-}"
CRYSTAL_TARGET="${2:-}"

if [[ -z "${SPARK_ID}" || -z "${CRYSTAL_TARGET}" ]]; then
    echo "[ERROR] Usage: $0 <spark-id> <crystal-target-id>" >&2
    exit 1
fi

SPARKS_BASE="/var/lib/wonderland/sparks"
CRYSTALS_BASE="/var/lib/wonderland/crystals"
SPARK_DIR="${SPARKS_BASE}/${SPARK_ID}"
STAGING_DIR="${SPARK_DIR}/crystals"
TARGET_DIR="${CRYSTALS_BASE}/${CRYSTAL_TARGET}"
MANIFEST_FILE="crystal_manifest.json"

echo "[CRYSTAL] Initiating commit from Spark ${SPARK_ID} to Crystal ${CRYSTAL_TARGET}..."

if [[ ! -d "${STAGING_DIR}" ]]; then
    echo "[ERROR] Staging directory ${STAGING_DIR} does not exist." >&2
    exit 1
fi

# 1. Ensure target Crystal directory exists
sudo mkdir -p "${TARGET_DIR}"

# 2. Generate cryptographic manifest (SHA-256 digests for all staging files)
echo "[CRYSTAL] Generating cryptographic SHA-256 provenance manifest..."
cd "${STAGING_DIR}"

manifest_tmp=$(mktemp)
find . -type f | sort | while read -r file; do
    rel_path="${file#./}"
    # Compute sha256 portable across macOS and Linux
    if command -v sha256sum &>/dev/null; then
        sha256=$(sha256sum "${rel_path}" | awk '{print $1}')
    else
        sha256=$(shasum -a 256 "${rel_path}" | awk '{print $1}')
    fi
    size=$(stat -f%z "${rel_path}" 2>/dev/null || stat -c%s "${rel_path}" 2>/dev/null)
    echo "  {\"path\": \"${rel_path}\", \"sha256\": \"${sha256}\", \"size\": ${size}},"
done > "${manifest_tmp}"

# Clean up trailing comma and format into valid JSON
sed -i.bak '$ s/,$//' "${manifest_tmp}" && rm -f "${manifest_tmp}.bak"

timestamp=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
cat <<EOF > "${MANIFEST_FILE}"
{
  "crystal_id": "${CRYSTAL_TARGET}",
  "spark_id": "${SPARK_ID}",
  "committed_at": "${timestamp}",
  "artifacts": [
$(cat "${manifest_tmp}")
  ]
}
EOF
rm -f "${manifest_tmp}"
echo "[CRYSTAL] Manifest generated successfully at ${STAGING_DIR}/${MANIFEST_FILE}"

# 3. Atomically sync staging payload to persistent Crystal storage
echo "[CRYSTAL] Committing payload to persistent Crystal store at ${TARGET_DIR}..."
sudo rsync -a --delete "${STAGING_DIR}/" "${TARGET_DIR}/"

# 4. Generate Crystal Mesh Evidence record
EVIDENCE_DIR="/var/lib/wonderland/evidence"
sudo mkdir -p "${EVIDENCE_DIR}"
evidence_path="${EVIDENCE_DIR}/crystal_commit_${CRYSTAL_TARGET}_${timestamp//[^0-9]/}.json"

sudo cp "${TARGET_DIR}/${MANIFEST_FILE}" "${evidence_path}"
echo "[SUCCESS] Crystal ${CRYSTAL_TARGET} successfully committed and anchored with evidence record at ${evidence_path}"
