#!/usr/bin/env zsh
set -euo pipefail

wl_assets_mock() {
  local root asset_dir log_file
  root="$(_wl_root)"
  asset_dir="${ASSET_DIR:-$root/artifacts/mock-assets}"
  log_file="${LOG_FILE:-$asset_dir/serial-console.log}"

  print -u2 "==> Generating mock kernel and initrd stubs for CI..."
  mkdir -p "$asset_dir" "$(dirname "$log_file")"
  : > "$asset_dir/Image"
  : > "$asset_dir/initramfs-virt.img"

  print -u2 "==> Generating mock serial boot log..."
  cat <<'LOG' > "$log_file"
[    0.000000] Linux version 6.x.x-mock (wonderland) #1 SMP PREEMPT
[    0.500000] systemd[1]: Reached target Multi-User System.
[    1.000000] Spark ephemeral guest initialized successfully.
LOG
}
