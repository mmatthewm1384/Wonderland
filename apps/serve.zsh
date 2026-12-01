#!/usr/bin/env zsh
set -euo pipefail

APP_ROOT="/Users/wonderland/Wonderland/apps"
PORT="${1:-8080}"

if [[ ! -d "$APP_ROOT" ]]; then
  print -u2 "Missing directory: $APP_ROOT"
  exit 1
fi

existing_pids=$(lsof -ti :"$PORT" 2>/dev/null || true)
if [[ -n "$existing_pids" ]]; then
  print "Stopping existing listener(s) on port $PORT: $existing_pids"
  kill ${(f)existing_pids} 2>/dev/null || true
  sleep 0.3
fi

lan_ip=$(ipconfig getifaddr en0 2>/dev/null || true)

print "Serving $APP_ROOT on demand (foreground)..."
print "  Local Hub : http://localhost:${PORT}/"
print "  Synapse   : http://localhost:${PORT}/Synapse/web/synapse-app.html"
if [[ -n "$lan_ip" ]]; then
  print "  iPhone LAN: http://${lan_ip}:${PORT}/"
fi
print "Press Ctrl+C to stop."

cd "$APP_ROOT"
exec python3 -m http.server "$PORT"
