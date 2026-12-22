#!/usr/bin/env zsh
set -euo pipefail

# Usage:
#   ./mesh/ca/mint-node-cert.sh <node-name> <wg-ip> [ttl-days]
# Example:
#   ./mesh/ca/mint-node-cert.sh m4-air 10.77.0.1 7

NODE_NAME="${1:?usage: mint-node-cert.sh <node-name> <wg-ip> [ttl-days]}"
WG_IP="${2:?usage: mint-node-cert.sh <node-name> <wg-ip> [ttl-days]}"
TTL_DAYS="${3:-7}"

MESH_ROOT="/Users/wonderland/Wonderland/mesh"
CA_DIR="${MESH_ROOT}/ca/root"
NODE_DIR="${MESH_ROOT}/nodes/${NODE_NAME}/mtls"

mkdir -p "${CA_DIR}" "${NODE_DIR}"
chmod 700 "${CA_DIR}" "${NODE_DIR}"

# 1. Initialize offline root CA once
if [[ ! -f "${CA_DIR}/ca.key" ]]; then
  openssl genpkey -algorithm ED25519 -out "${CA_DIR}/ca.key"
  chmod 600 "${CA_DIR}/ca.key"
  openssl req -x509 -new -key "${CA_DIR}/ca.key" \
    -days 3650 \
    -subj "/CN=Wonderland Crystal Mesh Root CA" \
    -addext "basicConstraints=critical,CA:TRUE,pathlen:0" \
    -addext "keyUsage=critical,keyCertSign,cRLSign" \
    -out "${CA_DIR}/ca.crt"
fi

# 2. Generate node key + CSR
openssl genpkey -algorithm ED25519 -out "${NODE_DIR}/node.key"
chmod 600 "${NODE_DIR}/node.key"
openssl req -new -key "${NODE_DIR}/node.key" \
  -subj "/CN=${NODE_NAME}.mesh.wonderland.local" \
  -out "${NODE_DIR}/node.csr"

# 3. Sign short-lived leaf cert with explicit SANs (clientAuth + serverAuth)
EXT_FILE="${NODE_DIR}/node.ext"
cat > "${EXT_FILE}" <<EOF
basicConstraints=CA:FALSE
keyUsage=critical,digitalSignature
extendedKeyUsage=serverAuth,clientAuth
subjectAltName=DNS:${NODE_NAME}.mesh.wonderland.local,IP:${WG_IP}
EOF

openssl x509 -req \
  -in "${NODE_DIR}/node.csr" \
  -CA "${CA_DIR}/ca.crt" \
  -CAkey "${CA_DIR}/ca.key" \
  -CAcreateserial \
  -days "${TTL_DAYS}" \
  -extfile "${EXT_FILE}" \
  -out "${NODE_DIR}/node.crt"

cp "${CA_DIR}/ca.crt" "${NODE_DIR}/ca.crt"
rm -f "${NODE_DIR}/node.csr" "${EXT_FILE}"

echo "OK: minted ${NODE_DIR}/node.crt (SAN=DNS:${NODE_NAME}.mesh.wonderland.local,IP:${WG_IP}, ttl=${TTL_DAYS}d)"
