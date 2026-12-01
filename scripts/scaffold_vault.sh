#!/usr/bin/env zsh
set -euo pipefail

VAULT_DIR="vaults/daemonless-machine"
mkdir -p "$VAULT_DIR/.obsidian/plugins/longform"
mkdir -p "$VAULT_DIR/.obsidian/snippets"

echo "==> Generating manuscript skeleton files in $VAULT_DIR..."

cat << 'EOF' > "$VAULT_DIR/00-Preface.md"

Preface

EOF

cat << 'EOF' > "$VAULT_DIR/01-Introduction.md"

Introduction: The Architecture of Unnecessary Persistence

EOF

cat << 'EOF' > "$VAULT_DIR/02-Chapter-1.md"

Chapter 1: The Daemon Tax

EOF

cat << 'EOF' > "$VAULT_DIR/03-Chapter-2.md"

Chapter 2: The Deterministic Lifecycle

EOF

cat << 'EOF' > "$VAULT_DIR/04-Chapter-3.md"

Chapter 3: Ephemeral Micro-Virtualization

EOF

cat << 'EOF' > "$VAULT_DIR/05-Chapter-4.md"

Chapter 4: Zero-Copy IPC via Shared Memory

EOF

cat << 'EOF' > "$VAULT_DIR/06-Chapter-5.md"

Chapter 5: Content-Addressable Persistence

EOF

cat << 'EOF' > "$VAULT_DIR/07-Chapter-6.md"

Chapter 6: Zero-Trace Storage & Hardware-Anchored Trust

EOF

cat << 'EOF' > "$VAULT_DIR/08-Chapter-7.md"

Chapter 7: Policy-Driven Execution Contracts

EOF

cat << 'EOF' > "$VAULT_DIR/09-Chapter-8.md"

Chapter 8: Peer-to-Peer Sync Without Central Brokers

EOF

cat << 'EOF' > "$VAULT_DIR/10-Appendix.md"

Appendix: The daemonless-ref Reference Harness

EOF

echo "==> All 10 manuscript chapter skeletons generated successfully."
