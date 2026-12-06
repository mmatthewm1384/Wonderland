wl_rclone_pull_probe_script() {
  emulate -L zsh
  set -euo pipefail

  local remote_name="${1:-gdrive}"
  local remote_search_root="${2:-Wonderland}"
  local script_filename="collect_m4_hardware_probes.zsh"
  local target_dir="/Users/wonderland/Wonderland/silent-silicon-md/scripts"
  local target_file="${target_dir}/${script_filename}"
  local stamp
  stamp="$(date -u +%Y%m%dT%H%M%SZ)"
  local tmp_file=""
  local backup_file="${target_file}.${stamp}.bak"
  local created_backup=0

  cleanup_tmp() {
    if [[ -n "${tmp_file}" && -e "${tmp_file}" ]]; then
      rm -f "${tmp_file}"
    fi
  }
  trap cleanup_tmp EXIT INT TERM

  mkdir -p "${target_dir}"

  local rel_path
  rel_path="$(rclone lsf -R "${remote_name}:${remote_search_root}" --files-only --include "${script_filename}" | head -n 1)"
  if [[ -z "${rel_path}" ]]; then
    echo "ERROR: ${script_filename} not found under ${remote_name}:${remote_search_root}" >&2
    return 1
  fi

  local remote_sha256=""
  remote_sha256="$(rclone hashsum SHA-256 "${remote_name}:${remote_search_root}/${rel_path}" 2>/dev/null | awk '{print tolower($1)}' || true)"

  if [[ -f "${target_file}" ]]; then
    cp -p "${target_file}" "${backup_file}"
    created_backup=1
    echo "Backed up existing file to: ${backup_file}"
  fi

  tmp_file="$(mktemp "${target_dir}/.${script_filename}.XXXXXX")"
  rclone copyto "${remote_name}:${remote_search_root}/${rel_path}" "${tmp_file}"

  if [[ ! -s "${tmp_file}" ]]; then
    echo "ERROR: Downloaded 0 bytes from ${remote_name}:${remote_search_root}/${rel_path}; aborting before overwrite." >&2
    return 1
  fi

  local local_sha256
  local_sha256="$(shasum -a 256 "${tmp_file}" | awk '{print tolower($1)}')"

  if [[ -n "${remote_sha256}" && "${remote_sha256}" != "${local_sha256}" ]]; then
    echo "ERROR: SHA-256 mismatch (remote=${remote_sha256}, local=${local_sha256}); aborting before overwrite." >&2
    return 1
  fi

  chmod 0755 "${tmp_file}"
  mv "${tmp_file}" "${target_file}"
  tmp_file=""

  echo "Installed ${target_file} ($(wc -c < "${target_file}" | tr -d ' ') bytes)"
  echo "SHA-256: ${local_sha256}"
  if [[ -n "${remote_sha256}" ]]; then
    echo "Remote SHA-256 verified: ${remote_sha256}"
  else
    echo "Remote SHA-256: not returned by remote; local SHA-256 recorded above."
  fi

  if (( created_backup )); then
    echo "Rollback command: mv \"${backup_file}\" \"${target_file}\""
  fi
}
