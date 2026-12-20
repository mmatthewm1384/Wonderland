#!/usr/bin/env zsh
set -u

EXIT_IP="${WL_TAILSCALE_EXIT_IP:-100.88.221.89}"
IPHONE_IP="${WL_TAILSCALE_IPHONE_IP:-100.103.209.49}"
EXPECTED_EGRESS="${WL_EXPECTED_EGRESS_IP:-}"
SYNC_DIR="/Users/wonderland/Wonderland/syncthing-shared-docs"
COMMON_IGNORE="/Users/wonderland/Wonderland/.stignore-common"
failures=0

check() {
  local label="$1"
  local rc="$2"
  if [ "$rc" -eq 0 ]; then
    printf "PASS  %s\n" "$label"
  else
    printf "FAIL  %s\n" "$label"
    failures=$((failures + 1))
  fi
}

# 1. IPv4 forwarding
fwd=$(sysctl -n net.inet.ip.forwarding 2>/dev/null || echo 0)
check "ip_forwarding_enabled (got=${fwd})" "$([ "$fwd" = "1" ]; echo $?)"

# 2. Tailscale exit-node advertisement (IPv4 + IPv6)
prefs_out=$(tailscale debug prefs 2>/dev/null || true)
has_v4=$(printf "%s\n" "$prefs_out" | grep -q "\"0.0.0.0/0\""; echo $?)
has_v6=$(printf "%s\n" "$prefs_out" | grep -q "\"::/0\""; echo $?)
check "exit_node_advertised_v4_v6" "$([ "$has_v4" -eq 0 ] && [ "$has_v6" -eq 0 ]; echo $?)"

# 3. iphone171 online in tailscale status
status_out=$(tailscale status 2>/dev/null || true)
iphone_line=$(printf "%s\n" "$status_out" | grep -E "iphone171|${IPHONE_IP}" || true)
iphone_online=$( [ -n "$iphone_line" ] && ! printf "%s\n" "$iphone_line" | grep -q "offline"; echo $? )
check "iphone171_online (${IPHONE_IP})" "$iphone_online"

# 4. iphone171 tailscale ping
ping_out=$(tailscale ping -c 2 "$IPHONE_IP" 2>&1 || true)
ping_ok=$(printf "%s\n" "$ping_out" | grep -q "pong"; echo $?)
check "iphone171_ping (${IPHONE_IP})" "$ping_ok"

# 5. MacBook IPv4 egress
egress_ip=$(curl -4fsS --max-time 5 https://ifconfig.me 2>/dev/null || true)
if [ -n "$EXPECTED_EGRESS" ]; then
  check "macbook_egress_ipv4 (got=${egress_ip:-none}, expected=${EXPECTED_EGRESS})" "$([ "$egress_ip" = "$EXPECTED_EGRESS" ]; echo $?)"
else
  check "macbook_egress_ipv4 (${egress_ip:-none})" "$([ -n "$egress_ip" ]; echo $?)"
fi

# 6. Syncthing listening on Tailscale 100.88.221.89:8384
sync_listen=$(lsof -nP -iTCP:8384 -sTCP:LISTEN 2>/dev/null | grep -q "${EXIT_IP}:8384"; echo $?)
check "syncthing_listen (${EXIT_IP}:8384)" "$sync_listen"

# 7. Syncthing folder markers & ignore files
markers_ok=$(
  [ -d "${SYNC_DIR}/.stfolder" ] &&
  [ -f "${SYNC_DIR}/.stignore" ] &&
  [ -f "${COMMON_IGNORE}" ];
  echo $?
)
check "syncthing_markers_and_ignores" "$markers_ok"

echo "---"
echo "Failures: ${failures}"
exit "$failures"
