#!/usr/bin/env zsh
set -o pipefail

aura_dl_usage() {
  cat <<'USAGE'
Usage: aura-dl [--no-prompt] [--192k] [--stage-ios] [--no-stage-ios] [--archive PATH] <url-or-id> [more urls/ids...]
USAGE
}

_aura_require_cmd() {
  local cmd="$1"
  command -v "$cmd" >/dev/null 2>&1 || { print -u2 -- "[aura-dl] missing command: $cmd"; return 1; }
}

_aura_sha256() {
  local file="$1"
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$file" | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$file" | awk '{print $1}'
  else
    print -u2 -- "[aura-dl] no SHA-256 tool found"; return 1
  fi
}

_aura_json_escape() {
  local str="$1"
  str="${str//\\/\\\\}"
  str="${str//\"/\\\"}"
  str="${str//$'\n'/\\n}"
  str="${str//$'\r'/\\r}"
  str="${str//$'\t'/\\t}"
  printf '%s' "$str"
}

_aura_fetch_source() {
  local target="$1" raw_dir="$2" archive_file="$3"
  local cookies_file="${HOME}/.config/yt-dlp/cookies.txt"
  local -a base_args=(
    --ignore-config --no-playlist
    --format "bestaudio[abr<=96]/bestaudio/best"
    --extract-audio --audio-format m4a
    --add-metadata --embed-thumbnail
    --sleep-requests 1 --download-archive "$archive_file"
    -o "${raw_dir}/%(id)s.%(ext)s"
  )
  yt-dlp "${base_args[@]}" "$target" && return 0
  if [[ -r "$cookies_file" ]]; then
    print -u2 -- "[aura-dl] retrying with cookies.txt for: ${target}"
    yt-dlp "${base_args[@]}" --cookies "$cookies_file" "$target" && return 0
  fi
  print -u2 -- "[aura-dl] failed to acquire source: ${target}"
  return 1
}

_aura_two_pass_normalize() {
  local input_file="$1" output_file="$2" sample_rate="$3" bitrate="$4" channels="$5"
  [[ -n "$input_file" && -f "$input_file" ]] || return 1

  local trim_filter="silenceremove=start_periods=1:start_duration=0.25:start_threshold=-55dB:detection=peak,areverse,silenceremove=start_periods=1:start_duration=0.25:start_threshold=-55dB:detection=peak,areverse,afade=t=in:d=0.015,afade=t=out:d=0.015"
  local pass1_log
  pass1_log="$(mktemp "${TMPDIR:-/tmp}/aura_pass1.XXXXXX.log")" || return 1

  if ! ffmpeg -hide_banner -loglevel info -i "$input_file" -vn \
      -af "${trim_filter},loudnorm=I=-16:TP=-1.5:LRA=11:print_format=json" \
      -f null - 2>"$pass1_log"; then
    rm -f "$pass1_log"; return 1
  fi

  local measured_i measured_tp measured_lra measured_thresh offset_val
  measured_i="$(awk -F'"' '/"input_i"/ {print $4}' "$pass1_log" | tail -n 1)"
  measured_tp="$(awk -F'"' '/"input_tp"/ {print $4}' "$pass1_log" | tail -n 1)"
  measured_lra="$(awk -F'"' '/"input_lra"/ {print $4}' "$pass1_log" | tail -n 1)"
  measured_thresh="$(awk -F'"' '/"input_thresh"/ {print $4}' "$pass1_log" | tail -n 1)"
  offset_val="$(awk -F'"' '/"target_offset"/ {print $4}' "$pass1_log" | tail -n 1)"
  rm -f "$pass1_log"

  [[ -n "$measured_i" && -n "$measured_tp" ]] || return 1

  local tmp_out="${output_file}.tmp.$$.m4a"
  local norm_filter="${trim_filter},loudnorm=I=-16:TP=-1.5:LRA=11:measured_I=${measured_i}:measured_TP=${measured_tp}:measured_LRA=${measured_lra}:measured_thresh=${measured_thresh}:offset=${offset_val:-0.0}:linear=true:print_format=summary"

  if ! ffmpeg -hide_banner -loglevel error -y -i "$input_file" -vn \
      -af "$norm_filter" -ac "$channels" -ar "$sample_rate" \
      -c:a aac -b:a "$bitrate" -movflags +faststart "$tmp_out"; then
    rm -f "$tmp_out"; return 1
  fi
  mv -f "$tmp_out" "$output_file"
}

_aura_write_sidecar_v15() {
  local sidecar_path="$1" track_id="$2" title="$3" source_ref="$4" audio_path="$5" sha256_hex="$6" sample_rate="$7" bitrate="$8" tier="$9"
  local created_utc tmp_sidecar
  created_utc="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  tmp_sidecar="${sidecar_path}.tmp.$$"
  cat >"$tmp_sidecar" <<JSON
{
  "schema": "AuraSidecarV15",
  "version": "1.5",
  "created_utc": "$(_aura_json_escape "$created_utc")",
  "track_id": "$(_aura_json_escape "$track_id")",
  "title": "$(_aura_json_escape "$title")",
  "source": "$(_aura_json_escape "$source_ref")",
  "tier": "$(_aura_json_escape "$tier")",
  "target_lufs": -16.0,
  "target_true_peak_dbtp": -1.5,
  "sample_rate_hz": ${sample_rate},
  "bitrate": "$(_aura_json_escape "$bitrate")",
  "audio_file": "$(_aura_json_escape "$(basename "$audio_path")")",
  "sha256": "$(_aura_json_escape "$sha256_hex")"
}
JSON
  mv -f "$tmp_sidecar" "$sidecar_path"
}

_aura_append_index() {
  local index_path="$1" track_id="$2" title="$3" audio_path="$4" sidecar_path="$5" sha256_hex="$6" tier="$7"
  local recorded_utc
  recorded_utc="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  mkdir -p "$(dirname "$index_path")"
  printf '{"recorded_utc":"%s","schema":"AuraSidecarV15","tier":"%s","track_id":"%s","title":"%s","audio_path":"%s","sidecar_path":"%s","sha256":"%s"}\n' \
    "$(_aura_json_escape "$recorded_utc")" "$(_aura_json_escape "$tier")" "$(_aura_json_escape "$track_id")" \
    "$(_aura_json_escape "$title")" "$(_aura_json_escape "$audio_path")" "$(_aura_json_escape "$sidecar_path")" \
    "$(_aura_json_escape "$sha256_hex")" >>"$index_path"
}

_aura_stage_ios() {
  local audio_path="$1" sidecar_path="$2"
  local stage_root="${AURA_IOS_STAGE_DIR:-/Users/wonderland/Music/AuraStageIOS}"
  mkdir -p "$stage_root"
  cp -f "$audio_path" "${stage_root}/$(basename "$audio_path")"
  cp -f "$sidecar_path" "${stage_root}/$(basename "$sidecar_path")"
}

_aura_verify_mono_audio() {
  local out_audio="$1"
  local sidecar_path="${2:-}"
  if [[ ! -s "$out_audio" ]]; then
    print -u2 -- "[aura-dl] sanity gate failed: missing or empty $out_audio"
    [[ -n "$sidecar_path" ]] && rm -f "$out_audio" "$sidecar_path"
    return 1
  fi

  local probe_info codec channels srate duration
  probe_info=$(ffprobe -v error -select_streams a:0 \
    -show_entries stream=codec_name,channels,sample_rate:format=duration \
    -of default=noprint_wrappers=1 "$out_audio" 2>/dev/null)
  codec=$(print -r -- "$probe_info" | awk -F= '$1=="codec_name"{print $2}')
  channels=$(print -r -- "$probe_info" | awk -F= '$1=="channels"{print $2}')
  srate=$(print -r -- "$probe_info" | awk -F= '$1=="sample_rate"{print $2}')
  duration=$(print -r -- "$probe_info" | awk -F= '$1=="duration"{print $2}')

  if [[ -z "$codec" ]] || ! awk -v c="$channels" -v sr="$srate" -v d="$duration" 'BEGIN {
    if (c + 0 != 1 || sr + 0 < 8000 || d + 0 <= 0.1) exit 1;
    exit 0;
  }'; then
    print -u2 -- "[aura-dl] sanity gate failed for $out_audio: codec=${codec:-none} ch=${channels:-?} sr=${srate:-?} dur=${duration:-?}"
    [[ -n "$sidecar_path" ]] && rm -f "$out_audio" "$sidecar_path"
    return 1
  fi

  local peak_raw
  peak_raw=$(ffmpeg -hide_banner -v error -i "$out_audio" \
    -af "astats=metadata=1:reset=0,ametadata=print:key=lavfi.astats.Overall.Peak_level:file=-" \
    -f null - 2>/dev/null | awk -F= '$1=="lavfi.astats.Overall.Peak_level"{print $2}' | tail -n 1)

  if ! awk -v p="$peak_raw" 'BEGIN {
    if (p == "" || p == "-inf" || p + 0 < -70.0 || p + 0 > 0.0) exit 1;
    exit 0;
  }'; then
    print -u2 -- "[aura-dl] sanity gate failed for $out_audio: peak=${peak_raw:-?} dBFS"
    [[ -n "$sidecar_path" ]] && rm -f "$out_audio" "$sidecar_path"
    return 1
  fi

  return 0
}

aura-dl() {
  setopt local_options rm_star_silent

  local no_prompt=0 export_192k=0 stage_ios=1
  local archive_file="${AURA_DL_ARCHIVE:-${HOME}/Music/.aura-dl-archive.txt}"
  local low_dir="${AURA_LOW_READY_DIR:-${HOME}/Music/AuraLowReady}"
  local hi_dir="${AURA_HI_READY_DIR:-${HOME}/Music/AuraReady}"
  local index_file="${AURA_INDEX_FILE:-${HOME}/Music/AuraLowReady/aura_index.jsonl}"
  local -a targets=()

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --no-prompt) no_prompt=1; shift ;;
      --192k) export_192k=1; shift ;;
      --stage-ios) stage_ios=1; shift ;;
      --no-stage-ios) stage_ios=0; shift ;;
      --archive) archive_file="$2"; shift 2 ;;
      -h|--help) aura_dl_usage; return 0 ;;
      --) shift; targets+=("$@"); break ;;
      -*) print -u2 -- "[aura-dl] unknown option: $1"; return 1 ;;
      *) targets+=("$1"); shift ;;
    esac
  done

  [[ ${#targets[@]} -gt 0 ]] || { aura_dl_usage; return 1; }
  _aura_require_cmd yt-dlp || return 1
  _aura_require_cmd ffmpeg || return 1
  _aura_require_cmd ffprobe || return 1

  mkdir -p "$low_dir" "$(dirname "$archive_file")"
  [[ "$export_192k" -eq 1 ]] && mkdir -p "$hi_dir"

  local raw_dir
  raw_dir="$(mktemp -d "${TMPDIR:-/tmp}/aura_raw.XXXXXX")" || return 1

  local status=0 target
  for target in "${targets[@]}"; do
    _aura_fetch_source "$target" "$raw_dir" "$archive_file" || { status=1; continue; }
    local src_file
    src_file="$(find "$raw_dir" -maxdepth 1 -type f | head -n 1)"
    if [[ -z "$src_file" || ! -f "$src_file" || ! -s "$src_file" ]]; then
      status=1
      rm -f "${raw_dir}"/* 2>/dev/null
      continue
    fi

    local base_name title low_out low_sidecar low_sha
    base_name="${src_file:t:r}"
    title="$(ffprobe -v quiet -show_entries format_tags=title -of default=nw=1:nk=1 "$src_file" 2>/dev/null)"
    [[ -z "$title" ]] && title="$base_name"

    low_out="${low_dir}/${base_name}.m4a"
    low_sidecar="${low_dir}/${base_name}.aura.json"

    if ! _aura_two_pass_normalize "$src_file" "$low_out" 44100 "64k" 1; then
      status=1
      rm -f "${raw_dir}"/* 2>/dev/null
      continue
    fi
    low_sha="$(_aura_sha256 "$low_out")" || { status=1; rm -f "${raw_dir}"/* 2>/dev/null; continue; }
    _aura_verify_mono_audio "$low_out" "$low_sidecar" || { status=1; rm -f "${raw_dir}"/* 2>/dev/null; continue; }
    _aura_write_sidecar_v15 "$low_sidecar" "$base_name" "$title" "$target" "$low_out" "$low_sha" 44100 "64k" "low-ready" || { status=1; rm -f "${raw_dir}"/* 2>/dev/null; continue; }
    _aura_append_index "$index_file" "$base_name" "$title" "$low_out" "$low_sidecar" "$low_sha" "low-ready"

    local hi_out="" hi_sidecar="" hi_sha=""
    if [[ "$export_192k" -eq 1 ]]; then
      hi_out="${hi_dir}/${base_name}.m4a"
      hi_sidecar="${hi_dir}/${base_name}.aura.json"
      if _aura_two_pass_normalize "$src_file" "$hi_out" 48000 "192k" 1; then
        hi_sha="$(_aura_sha256 "$hi_out")"
        _aura_verify_mono_audio "$hi_out" "$hi_sidecar" || { status=1; continue; }
        _aura_write_sidecar_v15 "$hi_sidecar" "$base_name" "$title" "$target" "$hi_out" "$hi_sha" 48000 "192k" "ready-192k"
        _aura_append_index "$index_file" "$base_name" "$title" "$hi_out" "$hi_sidecar" "$hi_sha" "ready-192k"
      else
        status=1
      fi
    fi

    if [[ "$stage_ios" -eq 1 ]]; then
      if [[ -n "$hi_out" && -n "$hi_sidecar" ]]; then
        _aura_stage_ios "$hi_out" "$hi_sidecar" || status=1
      else
        _aura_stage_ios "$low_out" "$low_sidecar" || status=1
      fi
    fi

    rm -f "${raw_dir}"/* 2>/dev/null
    [[ "$no_prompt" -eq 0 ]] && print -- "[aura-dl] completed: ${base_name} (${title})"
  done

  rm -rf "$raw_dir"
  return "$status"
}
