#!/usr/bin/env zsh
set -euo pipefail

# If arguments are passed (e.g. docker run image whoami), execute immediately 
# without printing MOTD or banner text to keep stdout clean for assertions.
if [ $# -gt 0 ]; then
    exec "$@"
fi

# Otherwise (interactive shell or Spark micro-VM boot), show MOTD and banner
if [ -f /etc/motd ]; then
    cat /etc/motd
fi

if [ -n "${WONDERLAND_SPARK_ID:-}" ]; then
    echo "[Spark] Initializing execution context for Spark: ${WONDERLAND_SPARK_ID}"
fi

echo "[WONDERLAND] Initializing virtual filesystems for Spark micro-VM..."
mount -t proc proc /proc 2>/dev/null || true
mount -t sysfs sysfs /sys 2>/dev/null || true
mount -t devtmpfs devtmpfs /dev 2>/dev/null || true
mkdir -p /dev/pts
mount -t devpts devpts /dev/pts 2>/dev/null || true

hostname -s "wonderland-spark" 2>/dev/null || echo "wonderland-spark" > /etc/hostname
ip link set lo up 2>/dev/null || true

echo "[WONDERLAND] Launching interactive console on hvc0..."

if command -v agetty >/dev/null 2>&1; then
    exec agetty --autologin wonderland --noclear 38400 hvc0 vt100
elif command -v getty >/dev/null 2>&1; then
    exec getty 38400 hvc0
else
    exec /bin/zsh || exec /bin/sh
fi
