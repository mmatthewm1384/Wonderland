#!/usr/bin/env zsh

aura-dl() {
  emulate -L zsh
  setopt pipefail

  local no_prompt=0 high_ready=0 force_dl=0 url=""

  while (( $# > 0 )); do
    case "$1" in
      --no-prompt)
        no_prompt=1
        ;;
      --high-ready)
        high_ready=1
        ;;
      --force)
        force_dl=1
        ;;
      --)
        shift
        (( $# > 0 )) && url="$1"
        break
        ;;
      -*)
        print -u2 -- "aura-dl: unknown option: $1"
        return 2
        ;;
      *)
        if [[ -z "$url" ]]; then
          url="$1"
        fi
        ;;
    esac
    shift
  done

  if [[ -z "$url" ]]; then
    print -u2 -- "usage: aura-dl [--no-prompt] [--high-ready] [--force] <youtube-url-or-11ch-id>"
    return 2
  fi

  if [[ "$url" =~ '^[A-Za-z0-9_-]{11}$' ]]; then
    url="https://www.youtube.com/watch?v=${url}"
  fi

  local candidate_id="" upper_url="${url:u}"
  case "$upper_url" in
    *'REAL_11CH_ID'*|*'FRESH_11CH_ID'*|*'BARE_11CH_ID'*|*'NEW_11CH_ID'*|*'VIDEO_ID'*|*'YOUR_ID_HERE'*|*'<%'*|*'%>'*|*'<'*|*'>'*| *'%3C'* | *'%3E'* )
      print -u2 -- "aura-dl: rejected placeholder or bracketed URL/ID: $url"
      return 2
      ;;
  esac

  if [[ "$url" =~ '[?&]v=([^&#]+)' ]]; then
    candidate_id="${match[1]}"
  elif [[ "$url" =~ 'youtu\.be/([^?&#/]+)' ]]; then
    candidate_id="${match[1]}"
  elif [[ "$url" =~ '/(shorts|live|embed)/([^?&#/]+)' ]]; then
    candidate_id="${match[2]}"
  fi

  if [[ ! "$candidate_id" =~ '^[A-Za-z0-9_-]{11}$' ]]; then
    print -u2 -- "aura-dl: invalid or non-11-character YouTube ID '${candidate_id:-<none>}' from URL: $url"
    return 2
  fi

  local inbox_dir="$HOME/Music/AuraInbox"
  local low_ready_dir="$HOME/Music/AuraLowReady"
  local high_ready_dir="$HOME/Music/AuraReady"
  local archive_file="$HOME/.config/yt-dlp/aura-archive.txt"
  local cookies_file="$HOME/.config/yt-dlp/cookies.txt"
  local index_file="$low_ready_dir/aura-index.jsonl"
  local stamp
  stamp="$(date +%Y%m%d_%H%M%S)_$$"
  local work_dir="$inbox_dir/work_${stamp}"

  mkdir -p "$work_dir" "$low_ready_dir" "$(dirname "$archive_file")"
  touch "$archive_file" "$index_file"
  (( high_ready )) && mkdir -p "$high_ready_dir"

  local -a base_args=(
    --ignore-config
    --no-playlist
    --sleep-requests 1
    -f "bestaudio[ext=m4a][abr<=96]/bestaudio[abr<=96]/bestaudio[ext=m4a]/bestaudio"
    -o "$work_dir/%(id)s.%(ext)s"
  )
  (( ! force_dl )) && base_args+=(--download-archive "$archive_file")

  if ! yt-dlp "${base_args[@]}" "$url"; then
    if [[ -f "$cookies_file" ]]; then
      yt-dlp "${base_args[@]}" --cookies "$cookies_file" "$url" || {
        rm -rf "$work_dir"
        return 1
      }
    else
      if (( no_prompt == 0 )); then
        print -u2 -- "aura-dl: yt-dlp failed and $cookies_file not found."
      fi
      rm -rf "$work_dir"
      return 1
    fi
  fi

  local raw_audio
  raw_audio=("$work_dir"/*(N.om[1]))
  if [[ -z "$raw_audio" || ! -f "$raw_audio" ]]; then
    print -u2 -- "aura-dl: no downloaded audio file produced in $work_dir"
    rm -rf "$work_dir"
    return 1
  fi

  local track_id="${raw_audio:t:r}"
  local out_m4a="$low_ready_dir/${track_id}.m4a"
  local out_json="$low_ready_dir/${track_id}.json"
  local tmp_m4a="$work_dir/${track_id}_norm.m4a"

  local probe_dur fade_out_start
  probe_dur="$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$raw_audio" 2>/dev/null || print -r -- "0")"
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
      -i "$raw_audio" \
      -af "${af_trim},loudnorm=I=-16:TP=-1.5:LRA=11:print_format=json" \
      -f null - 2>&1 | awk '
        /^\{/ { capture=1 }
        capture { print }
        /^\}/ && capture { exit }
      '
  )"

  if [[ -z "$pass1_json" ]]; then
    print -u2 -- "aura-dl: loudnorm pass 1 returned no JSON telemetry"
    rm -rf "$work_dir"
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

  ffmpeg -hide_banner -loglevel error -y \
    -i "$raw_audio" \
    -af "$af_pass2" \
    -c:a aac -b:a 64k -ar 44100 -ac 2 \
    "$tmp_m4a"

  mv -f "$tmp_m4a" "$out_m4a"

  local hq_out_path_json="null"
  if (( high_ready )); then
    local out_hq="$high_ready_dir/${track_id}.m4a"
    ffmpeg -hide_banner -loglevel error -y \
      -i "$raw_audio" \
      -af "$af_pass2" \
      -c:a aac -b:a 192k -ar 48000 -ac 2 \
      "$out_hq"
    hq_out_path_json="$(jq -rn --arg p "$out_hq" '$p')"
  fi

  local sha256_hex indexed_at
  sha256_hex="$(shasum -a 256 "$out_m4a" | awk '{print $1}')"
  indexed_at="$(date -u +%Y-%m-%dT%H:%M:%S.000000+00:00)"

  jq -n \
    --arg schema_version "1.5.0" \
    --arg output_file "${track_id}.m4a" \
    --arg output_path "$out_m4a" \
    --arg sha256 "$sha256_hex" \
    --arg bitrate "64k" \
    --argjson channels 2 \
    --argjson sample_rate_hz 44100 \
    --argjson target_lufs "-16.0" \
    --argjson target_dbtp "-1.5" \
    --argjson aura_mono_enforced true \
    '{
      schema_version: $schema_version,
      output_file: $output_file,
      output_path: $output_path,
      sha256: $sha256,
      channels: $channels,
      sample_rate_hz: $sample_rate_hz,
      bitrate: $bitrate,
      target_lufs: $target_lufs,
      target_dbtp: $target_dbtp,
      aura_mono_enforced: $aura_mono_enforced
    }' > "$out_json"

  jq -cn \
    --arg indexed_at "$indexed_at" \
    --arg schema_version "1.5.0" \
    --arg id "$track_id" \
    --arg output_file "${track_id}.m4a" \
    --arg output_path "$out_m4a" \
    --argjson hq_output_path "$hq_out_path_json" \
    --arg sidecar_path "$out_json" \
    --arg sha256 "$sha256_hex" \
    --arg bitrate "64k" \
    --argjson channels 2 \
    --argjson sample_rate_hz 44100 \
    --argjson target_lufs "-16.0" \
    --argjson target_dbtp "-1.5" \
    --argjson aura_mono_enforced true \
    --arg source_url "$url" \
    '{
      indexed_at: $indexed_at,
      schema_version: $schema_version,
      id: $id,
      title: null,
      output_file: $output_file,
      output_path: $output_path,
      hq_output_path: $hq_output_path,
      sidecar_path: $sidecar_path,
      sha256: $sha256,
      channels: $channels,
      sample_rate_hz: $sample_rate_hz,
      bitrate: $bitrate,
      target_lufs: $target_lufs,
      target_dbtp: $target_dbtp,
      aura_mono_enforced: $aura_mono_enforced,
      source_url: $source_url
    }' >> "$index_file"

  if ! jq empty "$out_json" 2>/dev/null; then
    print -u2 -- "aura-dl: sidecar JSON failed jq parse check: $out_json"
    rm -f -- "$out_json"
    rm -rf "$work_dir"
    return 1
  fi

  local sidecar_sha actual_sha
  sidecar_sha="$(jq -er '.sha256 // empty' "$out_json" 2>/dev/null || true)"
  actual_sha="$(shasum -a 256 "$out_m4a" | awk '{print $1}')"

  if [[ -z "$sidecar_sha" || "$sidecar_sha" != "$actual_sha" ]]; then
    print -u2 -- "aura-dl: sidecar sha256 mismatch for $out_m4a (sidecar=${sidecar_sha:-<empty>} actual=${actual_sha})"
    rm -f -- "$out_json"
    rm -rf "$work_dir"
    return 1
  fi

  if [[ ! -s "$index_file" ]]; then
    print -u2 -- "aura-dl: index file missing or empty: $index_file"
    rm -rf "$work_dir"
    return 1
  fi

  local last_index_line index_sha index_id
  last_index_line="$(tail -n 1 "$index_file")"
  if ! printf '%s\n' "$last_index_line" | jq empty 2>/dev/null; then
    print -u2 -- "aura-dl: last aura-index.jsonl entry failed jq parse check: $index_file"
    rm -rf "$work_dir"
    return 1
  fi

  index_id="$(printf '%s\n' "$last_index_line" | jq -er '.id // empty' 2>/dev/null || true)"
  index_sha="$(printf '%s\n' "$last_index_line" | jq -er '.sha256 // empty' 2>/dev/null || true)"

  if [[ "$index_id" != "$track_id" || -z "$index_sha" || "$index_sha" != "$actual_sha" ]]; then
    print -u2 -- "aura-dl: last index entry mismatch for $track_id (id=${index_id:-<empty>} sha=${index_sha:-<empty>} actual=${actual_sha})"
    rm -rf "$work_dir"
    return 1
  fi

  rm -rf "$work_dir"
  print -r -- "READY: $out_m4a ($actual_sha)"
}

aura-stage-ios() {
  emulate -L zsh
  setopt local_options pipefail no_aliases

  local low_dir="${AURA_LOW_DIR:-$HOME/Music/AuraLowReady}"
  local stage_dir="${AURA_IOS_STAGE_DIR:-$HOME/Music/AuraStageIOS}"
  local index_file="${AURA_INDEX_FILE:-$low_dir/aura-index.jsonl}"
  local -i dry_run=0 clean_first=0

  while (( $# > 0 )); do
    case "$1" in
      --dry-run) dry_run=1 ;;
      --clean) clean_first=1 ;;
      -h|--help)
        print -r -- "Usage: aura-stage-ios [--dry-run] [--clean]"
        return 0
        ;;
      *)
        print -u2 -- "[aura-stage-ios] Unknown option: $1"
        return 2
        ;;
    esac
    shift
  done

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
    if sc.get("schema_version") != "1.5.0":
        print(f"[aura-stage-ios] Skip {stem}: expected schema_version 1.5.0, got {sc.get('schema_version')!r}", file=sys.stderr)
        skipped_count += 1
        continue
    expected_sha = (sc.get("sha256") or "").strip().lower()
    with open(m4a_path, "rb") as af:
        actual_sha = hashlib.file_digest(af, "sha256").hexdigest().lower()
    if not expected_sha or actual_sha != expected_sha:
        print(f"[aura-stage-ios] Skip {stem}: SHA-256 mismatch", file=sys.stderr)
        skipped_count += 1
        continue
    if dry_run:
        print(f"[aura-stage-ios] DRY-RUN stage: {m4a_path} + {sidecar_path} -> {stage_dir}")
    else:
        shutil.copy2(m4a_path, os.path.join(stage_dir, os.path.basename(m4a_path)))
        shutil.copy2(sidecar_path, os.path.join(stage_dir, os.path.basename(sidecar_path)))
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
