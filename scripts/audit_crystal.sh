#!/usr/bin/env zsh
set -euo pipefail
cd /Users/Wonderland/wonderland
source .venv/bin/activate
export PYTHONPATH=.
python3 -m wonderland.crystals.audit
