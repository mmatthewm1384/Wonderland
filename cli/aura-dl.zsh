#!/usr/bin/env zsh

aura_dl() {
  emulate -L zsh
  setopt pipefail

  local no_prompt=0 high_ready=0 force_dl=0 url=""
  while (( $# > 0 )); do
    case "$1" in
      --no-prompt) no_prompt=1 ;;
      --high-ready) high_ready=1 ;;
      --force) force_dl=1 ;;
      -*) print -u 2 -- "aura_dl: unknown flag: $1"; return 2 ;;
      *) url="$1" ;;
    esac
    shift
  done

  if [[ -z "$url" ]]; then
    print -u 2 -- "Usage: aura_dl [--no-prompt] [--high-ready] [--force] <youtube-url>"
    return 2
  fi

  local low_dir="${HOME}/Music/AuraLowReady"
  local high_dir="${HOME}/Music/AuraReady"
  local work_dir="/tmp/aura-dl-work"
  local archive_file="${low_dir}/.aura-dl-archive.txt"
  local cookies_file="${HOME}/.config/yt-dlp/cookies.txt"

  mkdir -p "$low_dir" "$work_dir"
  rm -f "${work_dir}"/*(N)
  (( high_ready )) && mkdir -p "$high_dir"

  local -a dl_base=(
    yt-dlp --ignore-config --no-progress
    --sleep-requests 1
    -f "ba[format_id!*=drc][abr<=96]/b[height<=240]"
    -o "${work_dir}/%(id)s.%(ext)s"
  )
  (( ! force_dl )) && dl_base+=(--download-archive "$archive_file")

  if ! "${dl_base[@]}" "$url"; then
    if [[ -f "$cookies_file" ]]; then
      "${dl_base[@]}" --cookies "$cookies_file" "$url" || return 1
    else
      print -u 2 -- "aura_dl: cookieless fetch failed and ${cookies_file} not found"
      return 1
    fi
  fi

  local -a raw_files
  raw_files=("${work_dir}"/*(N.om))
  if (( ${#raw_files[@]} == 0 )); then
    print -u 2 -- "aura_dl: no downloaded media found in ${work_dir} (URL may already be in archive; pass --force to retry)"
    return 1
  fi

  local src="${raw_files[1]}"
  local base_name="${src:t:r}"
  local out_low="${low_dir}/${base_name}.m4a"
  local sidecar="${low_dir}/${base_name}.json"

  local probe_dur
  probe_dur="$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$src" 2>/dev/null || print -r -- "0")"
  local fade_out_start
  fade_out_start="$(
    python3 -c '
import sys
dur = float(sys.argv[1] or 0.0)
print(f"{max(0.0, dur - 0.015):.3f}")
' "$probe_dur"
  )"

  local af_trim="silenceremove=start_periods=1:start_duration=0.25:start_threshold=-55dB:detection=peak,areverse,silenceremove=start_periods=1:start_duration=0.25:start_threshold=-55dB:detection=peak,areverse,afade=t=in:d=0.015,afade=t=out:st=${fade_out_start}:d=0.015"

  local pass1_json
  pass1_json="$(
    ffmpeg -hide_banner -nostats -y \
      -i "$src" \
      -af "${af_trim},loudnorm=I=-16:TP=-1.5:LRA=11:print_format=json" \
      -f null - 2>&1 | awk '
        /^\{/ { capture=1 }
        capture { print }
        /^\}/ && capture { exit }
      '
  )"

  if [[ -z "$pass1_json" ]]; then
    print -u 2 -- "aura_dl: loudnorm pass 1 returned no JSON telemetry"
    return 1
  fi

  local ln_i ln_tp ln_lra ln_thresh
  eval "$(
    python3 -c '
import json, sys
d = json.loads(sys.argv[1])
for key in ("input_i", "input_tp", "input_lra", "input_thresh"):
    if key not in d:
        raise SystemExit(f"missing {key}")
for var, key in (
    ("ln_i", "input_i"),
    ("ln_tp", "input_tp"),
    ("ln_lra", "input_lra"),
    ("ln_thresh", "input_thresh"),
):
    print(f"{var}={json.dumps(str(d[key]))}")
' "$pass1_json"
  )"

  local af_pass2="${af_trim},loudnorm=I=-16:TP=-1.5:LRA=11:measured_I=${ln_i}:measured_TP=${ln_tp}:measured_LRA=${ln_lra}:measured_thresh=${ln_thresh}:linear=true"

  ffmpeg -hide_banner -y \
    -i "$src" \
    -af "$af_pass2" \
    -ar 44100 -ac 2 -c:a aac -b:a 64k \
    "$out_low" || return 1

  python3 -c '
import hashlib, json, pathlib, sys
out_path, sidecar_path, target_lufs, target_dbtp, mono_enforced = sys.argv[1:]
p = pathlib.Path(out_path)
digest = hashlib.sha256(p.read_bytes()).hexdigest()
payload = {
    "schema_version": "1.5.0",
    "output_file": p.name,
    "output_path": str(p),
    "sha256": digest,
    "channels": 2,
    "sample_rate_hz": 44100,
    "bitrate": "64k",
    "target_lufs": float(target_lufs),
    "target_dbtp": float(target_dbtp),
    "aura_mono_enforced": mono_enforced == "true"
}
with open(sidecar_path, "w", encoding="utf-8") as fh:
    json.dump(payload, fh, indent=2)
    fh.write("\n")
' "$out_low" "$sidecar" "-16" "-1.5" "true"

  if (( high_ready )); then
    mkdir -p "$high_dir"
    ffmpeg -hide_banner -y \
      -i "$src" \
      -af "$af_pass2" \
      -ar 48000 -ac 2 -c:a aac -b:a 192k \
      "${high_dir}/${base_name}.m4a" || return 1
  elif (( ! no_prompt )); then
    print -n -r -- "Also write 48kHz/192k stereo to ~/Music/AuraReady? [y/N] "
    local reply
    read -r reply
    if [[ "$reply" == [yY]* ]]; then
      mkdir -p "$high_dir"
      ffmpeg -hide_banner -y \
        -i "$src" \
        -af "$af_pass2" \
        -ar 48000 -ac 2 -c:a aac -b:a 192k \
        "${high_dir}/${base_name}.m4a" || return 1
    fi
  fi

  rm -f "${work_dir}"/*(N)
  print -r -- "Wrote: $out_low"
  print -r -- "Wrote: $sidecar"
}

aura-stage-ios() {
  emulate -L zsh
  setopt local_options pipefail no_aliases

  local low_dir="${AURA_LOW_DIR:-$HOME/Music/AuraLowReady}"
  local stage_dir="${AURA_IOS_STAGE_DIR:-$HOME/Music/AuraStageIOS}"
  local index_file="${AURA_INDEX_FILE:-$low_dir/aura-index.jsonl}"
  local -i dry_run=0
  local -i clean_first=0
  local arg

  while (( $# > 0 )); do
    arg="$1"
    case "$arg" in
      --dry-run)
        dry_run=1
        ;;
      --clean)
        clean_first=1
        ;;
      -h|--help)
        print -r -- "Usage: aura-stage-ios [--dry-run] [--clean]"
        return 0
        ;;
      *)
        print -u2 -- "[aura-stage-ios] Unknown option: $arg"
        return 2
        ;;
    esac
    shift
  done

  if ! command -v python3 >/dev/null 2>&1; then
    print -u2 -- "[aura-stage-ios] Error: python3 is required."
    return 127
  fi

  if [[ ! -d "$low_dir" ]]; then
    print -u2 -- "[aura-stage-ios] Error: source directory not found: $low_dir"
    return 1
  fi

  python3 - "$low_dir" "$stage_dir" "$index_file" "$dry_run" "$clean_first" <<'PYEOF'
import glob, hashlib, json, os, shutil, sys

low_dir, stage_dir, index_file, dry_run_s, clean_first_s = sys.argv[1:6]
dry_run = dry_run_s == "1"
clean_first = clean_first_s == "1"

if clean_first and os.path.isdir(stage_dir) and not dry_run:
    for entry in os.listdir(stage_dir):
        p = os.path.join(stage_dir, entry)
        if os.path.isfile(p) or os.path.islink(p):
            os.remove(p)

if not dry_run:
    os.makedirs(stage_dir, exist_ok=True)

m4a_files = sorted(glob.glob(os.path.join(low_dir, "*.m4a")))
staged_count = 0
skipped_count = 0

for m4a_path in m4a_files:
    stem = os.path.splitext(os.path.basename(m4a_path))[0]
    sidecar_path = os.path.join(low_dir, f"{stem}.json")
    if not os.path.isfile(sidecar_path):
        print(f"[aura-stage-ios] Skip {stem}: missing sidecar {sidecar_path}", file=sys.stderr)
        skipped_count += 1
        continue

    try:
        with open(sidecar_path, "r", encoding="utf-8") as f:
            sc = json.load(f)
    except Exception as exc:
        print(f"[aura-stage-ios] Skip {stem}: invalid JSON ({exc})", file=sys.stderr)
        skipped_count += 1
        continue

    got_ver = sc.get("schema_version")
    if got_ver != "1.5.0":
        print(f"[aura-stage-ios] Skip {stem}: expected schema_version 1.5.0, got {got_ver!r}", file=sys.stderr)
        skipped_count += 1
        continue

    expected_sha = (sc.get("sha256") or "").strip().lower()
    with open(m4a_path, "rb") as af:
        actual_sha = hashlib.file_digest(af, "sha256").hexdigest().lower()

    if not expected_sha or actual_sha != expected_sha:
        print(f"[aura-stage-ios] Skip {stem}: SHA-256 mismatch", file=sys.stderr)
        skipped_count += 1
        continue

    dst_m4a = os.path.join(stage_dir, os.path.basename(m4a_path))
    dst_json = os.path.join(stage_dir, os.path.basename(sidecar_path))
    if dry_run:
        print(f"[aura-stage-ios] DRY-RUN stage: {m4a_path} + {sidecar_path} -> {stage_dir}")
    else:
        shutil.copy2(m4a_path, dst_m4a)
        shutil.copy2(sidecar_path, dst_json)
        print(f"[aura-stage-ios] Staged {stem} (.m4a + .json) -> {stage_dir}")
    staged_count += 1

if os.path.isfile(index_file):
    dst_idx = os.path.join(stage_dir, os.path.basename(index_file))
    if dry_run:
        print(f"[aura-stage-ios] DRY-RUN index: {index_file} -> {dst_idx}")
    else:
        shutil.copy2(index_file, dst_idx)

print(f"[aura-stage-ios] Summary: staged={staged_count} skipped={skipped_count} dest={stage_dir}")
sys.exit(0 if staged_count > 0 or skipped_count == 0 else 1)
PYEOF
}
