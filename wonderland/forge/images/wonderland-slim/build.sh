#!/usr/bin/env zsh
# ==============================================================================
# WONDERLAND PLATFORM — wonderland-slim Build Script
# Automatically detects container engine and anchors build context
# ==============================================================================

set -euo pipefail

# Resolve script directory for absolute build context anchoring
SCRIPT_DIR="${0:A:h}"
cd "${SCRIPT_DIR}"

TAG="trixie"
REGISTRY="local.wonderland.mesh"

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --tag)
            TAG="$2"
            shift 2
            ;;
        --registry)
            REGISTRY="$2"
            shift 2
            ;;
        *)
            echo "Unknown option: $1" >&2
            exit 1
            ;;
    esac
done

IMAGE_NAME="wonderland-slim"
FULL_IMAGE="${REGISTRY}/${IMAGE_NAME}:${TAG}"

echo "=== Wonderland Forge: Building ${IMAGE_NAME} (${TAG}) ==="

# Runtime Detection: Prefer docker if available and responsive, otherwise use nerdctl
if command -v docker &>/dev/null && docker info &>/dev/null; then
    ENGINE="docker"
elif command -v nerdctl &>/dev/null; then
    ENGINE="nerdctl"
else
    echo "[ERROR] Neither a running Docker daemon nor nerdctl could be detected." >&2
    echo "[HINT] Ensure Docker is running or Colima is active with nerdctl/containerd." >&2
    exit 1
fi

echo "[FORGE] Using container engine: ${ENGINE}"

# Build container image with explicit path context
${ENGINE} build -t "${FULL_IMAGE}" -t "${IMAGE_NAME}:${TAG}" .

echo "[SUCCESS] Built ${FULL_IMAGE} successfully via ${ENGINE}."
