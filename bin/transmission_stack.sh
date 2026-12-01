#!/usr/bin/env zsh
set -euo pipefail
cd /Users/wonderland/Wonderland
source .venv/bin/activate
export PYTHONPATH=.
python3 -m wonderland.stack.transmission
