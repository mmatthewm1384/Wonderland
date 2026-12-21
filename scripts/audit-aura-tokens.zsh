#!/usr/bin/env zsh
set -euo pipefail

ROOT="${1:-/Users/wonderland/Wonderland}"
STRICT_MODE="${WL_AURA_STRICT_SVG:-0}"

ALLOWLIST_FILES='^(aura-tokens\.json|aura-tokens\.css|AuraTheme\.swift|aura_theme\.rs)$'
CANONICAL_HEX='^(05070A|B00040|00F0FF|AA00FF|00FF66|F5F0E6)$'
SVG_SURFACE_HEX='^(05070A|B00040|00F0FF|AA00FF|00FF66|F5F0E6|9AA4B8|F3F5F8|0C1018|243044|8A94A6|131722|2A3142|1B2130|0B0D12|3A0A1D|B07D00|2E8B57|4A6FA5)$'

typeset -a code_hits svg_hits

while IFS= read -r -d '' file; do
  base="${file:t}"
  [[ "$base" =~ $ALLOWLIST_FILES ]] && continue
  case "$file" in
    */exports/*|*/.git/*|*/target/*|*/.build/*|*/node_modules/*) continue ;;
  esac

  ext="${file:e:l}"
  is_svg=0
  [[ "$ext" == "svg" ]] && is_svg=1

  while IFS=: read -r lineno content; do
    for tok in ${(u)=$(print -rn -- "$content" | grep -oE '#[0-9A-Fa-f]{6}\b' || true)}; do
      hex_val="${${(U)tok}#\#}"
      if (( is_svg )); then
        if (( STRICT_MODE )); then
          [[ "$hex_val" =~ $CANONICAL_HEX ]] || svg_hits+=("${file#$ROOT/}:${lineno}: #${hex_val}")
        else
          [[ "$hex_val" =~ $SVG_SURFACE_HEX ]] || svg_hits+=("${file#$ROOT/}:${lineno}: #${hex_val}")
        fi
      else
        [[ "$hex_val" =~ $CANONICAL_HEX ]] || code_hits+=("${file#$ROOT/}:${lineno}: #${hex_val}")
      fi
    done
  done < <(grep -nE '#[0-9A-Fa-f]{6}\b' "$file" 2>/dev/null || true)
done < <(
  find "$ROOT/book-wonderland-7ch" "$ROOT/tools/python" \
    -type f \( -name '*.py' -o -name '*.css' -o -name '*.svg' -o -name '*.md' -o -name '*.swift' -o -name '*.rs' -o -name '*.json' \) \
    -print0 2>/dev/null
)

if (( ${#code_hits[@]} > 0 )); then
  print -u2 "FAIL: Strict AURA hex violations outside token files:"
  printf '  %s\n' "${code_hits[@]}" >&2
fi

if (( ${#svg_hits[@]} > 0 )); then
  print -u2 "FAIL: Unallowlisted SVG diagram hex literals detected:"
  printf '  %s\n' "${svg_hits[@]}" >&2
fi

if (( ${#code_hits[@]} > 0 || ${#svg_hits[@]} > 0 )); then
  exit 1
fi

print -r -- "PASS: AURA token audit clean (root=${ROOT}, strict_svg=${STRICT_MODE})."
