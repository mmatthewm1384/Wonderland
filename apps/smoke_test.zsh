#!/usr/bin/env zsh
set -euo pipefail

APP_ROOT="/Users/wonderland/Wonderland/apps"
SERVE_SCRIPT="${APP_ROOT}/serve.zsh"
TEST_PORT="${1:-18080}"
SERVER_PID=""
SERVER_LOG="/tmp/wonderland-smoke-${TEST_PORT}.log"
TMP_DIR="/tmp/wonderland-smoke-body-${TEST_PORT}"

ROUTES=(
  "index.html"
  "providence.html"
  "sound-suite.html"
  "governance-digest.html"
  "Synapse/web/synapse-app.html"
  "manifest.webmanifest"
  "sw.js"
)

HTML_ROUTES=(
  "index.html"
  "providence.html"
  "sound-suite.html"
  "governance-digest.html"
  "Synapse/web/synapse-app.html"
)

cleanup() {
  local exit_code=$?
  if [[ -n "$SERVER_PID" ]] && kill -0 "$SERVER_PID" 2>/dev/null; then
    kill "$SERVER_PID" 2>/dev/null || true
    wait "$SERVER_PID" 2>/dev/null || true
  fi
  local listeners remaining
  listeners=$(lsof -tiTCP:"$TEST_PORT" -sTCP:LISTEN 2>/dev/null || true)
  if [[ -n "$listeners" ]]; then
    kill ${(f)listeners} 2>/dev/null || true
  fi

  remaining=""
  for _ in {1..10}; do
    remaining=$(lsof -nP -iTCP:"$TEST_PORT" -sTCP:LISTEN 2>/dev/null || true)
    [[ -z "$remaining" ]] && break
    sleep 0.05
  done

  if [[ -n "$remaining" ]]; then
    print -u2 "ERROR: TCP listener still active on port $TEST_PORT after cleanup:"
    print -u2 "$remaining"
    if [[ "$exit_code" -eq 0 ]]; then
      exit_code=1
    fi
  else
    print "Verified: no TCP listener remains on port $TEST_PORT."
  fi

  rm -rf "$TMP_DIR"
  rm -f "$SERVER_LOG"
  exit "$exit_code"
}

trap cleanup EXIT INT TERM

if [[ ! -x "$SERVE_SCRIPT" ]]; then
  print -u2 "Missing executable launcher: $SERVE_SCRIPT"
  exit 1
fi

VERIFY_SCRIPT="${APP_ROOT}/Synapse/verify_synapse_build.py"
if [[ ! -f "$VERIFY_SCRIPT" ]]; then
  print -u2 "Missing Synapse verification script: $VERIFY_SCRIPT"
  exit 1
fi

print "Running Synapse build & verification check before starting HTTP server..."
python3 "$VERIFY_SCRIPT"

EDGE_TEST_FILE="${APP_ROOT}/Synapse/test_synapse_edge_cases.py"
if [[ ! -f "$EDGE_TEST_FILE" ]]; then
  print -u2 "Missing Synapse edge-case test file: $EDGE_TEST_FILE"
  exit 1
fi

print "Running Synapse edge-case unit tests before starting HTTP server..."
python3 -W error -m unittest discover -s "${APP_ROOT}/Synapse" -p 'test_synapse_edge_cases.py'

mkdir -p "$TMP_DIR"

"$SERVE_SCRIPT" "$TEST_PORT" >"$SERVER_LOG" 2>&1 &
SERVER_PID=$!

ready=0
for _ in {1..30}; do
  if curl -fsS -o /dev/null "http://127.0.0.1:${TEST_PORT}/index.html" 2>/dev/null; then
    ready=1
    break
  fi
  sleep 0.1
done

if [[ "$ready" -ne 1 ]]; then
  print -u2 "Server failed to respond on port $TEST_PORT within 3.0s"
  [[ -f "$SERVER_LOG" ]] && cat "$SERVER_LOG" >&2
  exit 1
fi

failures=0

for route in "${ROUTES[@]}"; do
  url="http://127.0.0.1:${TEST_PORT}/${route}"
  safe_name="${route//\//_}"
  body_file="${TMP_DIR}/${safe_name}"
  code=$(curl -s -o "$body_file" -w "%{http_code}" "$url")
  if [[ "$code" == "200" ]]; then
    print "PASS [HTTP $code] $route"
  else
    print -u2 "FAIL [HTTP $code] $route"
    failures=$((failures + 1))
  fi
done

manifest_file="${TMP_DIR}/manifest.webmanifest"
if [[ -f "$manifest_file" ]]; then
  if python3 - "$manifest_file" << 'PY'
import json
import sys

with open(sys.argv[1], "r", encoding="utf-8") as fh:
    data = json.load(fh)

if not isinstance(data, dict):
    raise ValueError("Manifest root must be a JSON object")

for key in ("name", "short_name", "start_url"):
    val = data.get(key)
    if not isinstance(val, str) or not val.strip():
        raise ValueError(f"Missing or empty manifest field: {key}")

icons = data.get("icons")
if not isinstance(icons, list) or len(icons) == 0:
    raise ValueError("Manifest must contain a non-empty icons list")

for idx, icon in enumerate(icons):
    if not isinstance(icon, dict) or not str(icon.get("src", "")).strip():
        raise ValueError(f"Manifest icon[{idx}] missing src")

print(f"Manifest valid: name={data['name']!r}, icons={len(icons)}")
PY
  then
    print "PASS [MANIFEST JSON] manifest.webmanifest"
  else
    print -u2 "FAIL [MANIFEST JSON] manifest.webmanifest validation failed"
    failures=$((failures + 1))
  fi
else
  print -u2 "FAIL [MANIFEST JSON] missing downloaded manifest.webmanifest"
  failures=$((failures + 1))
fi

for html_route in "${HTML_ROUTES[@]}"; do
  safe_name="${html_route//\//_}"
  body_file="${TMP_DIR}/${safe_name}"
  if [[ ! -f "$body_file" ]]; then
    print -u2 "FAIL [HTML TITLE] missing body for $html_route"
    failures=$((failures + 1))
    continue
  fi

  title_val=$(python3 - "$body_file" << 'PY'
import re
import sys

with open(sys.argv[1], "r", encoding="utf-8", errors="replace") as fh:
    content = fh.read()

match = re.search(r"<title\b[^>]*>(.*?)</title>", content, flags=re.IGNORECASE | re.DOTALL)
if not match:
    sys.exit(1)

title = re.sub(r"\s+", " ", match.group(1)).strip()
if not title:
    sys.exit(1)

print(title)
PY
  ) || title_val=""

  if [[ -n "$title_val" ]]; then
    print "PASS [HTML TITLE] $html_route -> \"$title_val\""
  else
    print -u2 "FAIL [HTML TITLE] missing or empty <title> in $html_route"
    failures=$((failures + 1))
  fi
done

sw_file="${APP_ROOT}/sw.js"
if [[ -f "$sw_file" ]]; then
  if python3 - "$APP_ROOT" "$sw_file" << 'PY'
import re
import sys
from pathlib import Path

app_root = Path(sys.argv[1]).resolve()
sw_path = Path(sys.argv[2]).resolve()
content = sw_path.read_text(encoding="utf-8")

match = re.search(r"const\s+PRECACHE_URLS\s*=\s*\[(.*?)\];", content, flags=re.DOTALL)
if not match:
    raise ValueError("Could not find PRECACHE_URLS array in sw.js")

urls = re.findall(r"""["']([^"']+)["']""", match.group(1))
if not urls:
    raise ValueError("PRECACHE_URLS array in sw.js is empty")

checked = 0
for raw_url in urls:
    cleaned = raw_url.strip()
    if not cleaned:
        continue
    no_query = cleaned.split("?", 1)[0].split("#", 1)[0]
    if no_query in ("", ".", "./"):
        target = (app_root / "index.html").resolve()
    else:
        rel = no_query[2:] if no_query.startswith("./") else no_query.lstrip("/")
        target = (app_root / rel).resolve()

    if not str(target).startswith(str(app_root) + "/") and target != app_root:
        raise ValueError(f"Precache entry escapes APP_ROOT: {raw_url}")
    if not target.is_file():
        raise FileNotFoundError(f"Precache entry missing on disk: {raw_url} -> {target}")
    checked += 1

print(f"Verified {checked} sw.js precache file(s) exist on disk under {app_root}")
PY
  then
    print "PASS [SW PRECACHE] all precached paths exist on disk"
  else
    print -u2 "FAIL [SW PRECACHE] precache disk check failed"
    failures=$((failures + 1))
  fi
else
  print -u2 "FAIL [SW PRECACHE] missing sw.js at $sw_file"
  failures=$((failures + 1))
fi

if [[ "$failures" -gt 0 ]]; then
  print -u2 "Smoke test failed: $failures check(s) did not pass."
  exit 1
fi

print "Smoke test passed: all ${#ROUTES[@]} routes, manifest JSON, and ${#HTML_ROUTES[@]} HTML titles verified on port $TEST_PORT."
