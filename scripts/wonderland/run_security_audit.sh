#!/usr/bin/env bash
# ==============================================================================
# Wonderland Security Audit Pipeline Wrapper
# Executes intrusion monitoring, Crystal ledger verification, and summarization.
# ==============================================================================

set -euo pipefail

WORKSPACE_ROOT="/Users/Wonderland/wonderland"
cd "$WORKSPACE_ROOT"

echo "[INFO] === Step 1: Running Unauthorized Discovery & Intrusion Monitor ==="
python3 scripts/wonderland/monitor_unauthorized.py

echo ""
echo "[INFO] === Step 2: Verifying Crystal Ledger Integrity & Hash Chain ==="
python3 scripts/wonderland/verify_ledger.py

echo ""
echo "[INFO] === Step 3: Generating Security Summary Report ==="
python3 scripts/wonderland/summarize_ledger.py

echo ""
echo "[SUCCESS] Security audit pipeline completed successfully."
