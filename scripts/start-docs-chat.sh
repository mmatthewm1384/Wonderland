#!/usr/bin/env zsh
set -euo pipefail

ROOT="/Users/wonderland/Wonderland"
GOLDEN_IMG="$ROOT/images/debian-golden/out/golden-debian-trixie-0.1.0.img"
GOLDEN_SHA_FILE="$ROOT/images/debian-golden/out/golden-debian-trixie-0.1.0.img.sha256"

if [[ ! -d "$ROOT" ]]; then
  echo "ERROR: Workspace root not found at $ROOT" >&2
  exit 1
fi

# Read-only verification of the immutable golden Debian Trixie starting point
GOLDEN_STATUS="UNKNOWN (missing artifact)"
if [[ -f "$GOLDEN_IMG" && -f "$GOLDEN_SHA_FILE" ]]; then
  if (cd "$(dirname "$GOLDEN_IMG")" && shasum -a 256 -c "$(basename "$GOLDEN_SHA_FILE")" >/dev/null 2>&1); then
    GOLDEN_HASH="$(awk '{print $1}' "$GOLDEN_SHA_FILE")"
    GOLDEN_STATUS="KNOWN PASS ($GOLDEN_HASH)"
  else
    GOLDEN_STATUS="KNOWN FAIL (checksum mismatch)"
  fi
fi

# Read-only inventory of existing Markdown docs (excluding target/, build/, .git/)
typeset -a MD_FILES
while IFS= read -r rel_path; do
  [[ -n "$rel_path" ]] && MD_FILES+=("$rel_path")
done < <(
  cd "$ROOT" && find ./docs/standards ./docs/adrs ./docs/runbooks ./docs/architecture -maxdepth 3 -type f -name "*.md" 2>/dev/null | sort
)

# Required front matter keys for Wonderland governed docs
typeset -a REQUIRED_KEYS
REQUIRED_KEYS=(
  "Title"
  "Stable ID"
  "Status"
  "Version"
  "Owner/Authority"
  "Created"
  "Updated"
  "Governing Links"
)

AUDIT_REPORT=""
TOTAL_DOCS=${#MD_FILES[@]}
DEFICIENT_DOCS=0

for rel_path in "${MD_FILES[@]}"; do
  full_path="$ROOT/${rel_path#./}"
  first_line="$(head -n 1 "$full_path" 2>/dev/null || true)"

  if [[ "$first_line" != "---" ]]; then
    DEFICIENT_DOCS=$((DEFICIENT_DOCS + 1))
    AUDIT_REPORT+="- $rel_path: missing opening YAML front matter fence (---)"$'\n'
    continue
  fi

  # Extract lines between opening --- and closing ---
  fm_block="$(awk '
    NR == 1 && /^---[[:space:]]*$/ { in_fm = 1; next }
    in_fm && /^---[[:space:]]*$/ { exit }
    in_fm { print }
  ' "$full_path")"

  typeset -a issues_for_file
  issues_for_file=()
  created_val=""
  updated_val=""

  for key in "${REQUIRED_KEYS[@]}"; do
    raw_val="$(printf '%s\n' "$fm_block" \vert{} awk -v k="$key" '
      {
        line = $0
        sub(/\r$/, "", line)
        sub(/^[[:space:]-]+/, "", line)
        idx = index(line, ":")
        if (idx > 0) {
          key_part = substr(line, 1, idx - 1)
          gsub(/^[[:space:]]+|[[:space:]]+$/, "", key_part)
          if (tolower(key_part) == tolower(k)) {
            val = substr(line, idx + 1)
            sub(/^[[:space:]]+/, "", val)
            sub(/[[:space:]]+$/, "", val)
            gsub(/^["'\'']|["'\'']$/, "", val)
            print val
            exit
          }
        }
      }
    ')"

    if [[ -z "$raw_val" && "$key" == "Governing Links" ]]; then
      raw_val="$(printf '\%s\n' "$fm_block" | awk '
        BEGIN { cap = 0 }
        {
          l = $0; sub(/\r$/, "", l)
          if (!cap) {
            if (tolower(l) ~ /^[[:space:]-]*governing[[:space:]]+links[[:space:]]*:/) { cap = 1 }
          } else {
            if (l ~ /^[[:space:]]*-[[:space:]]+/) { print l; exit }
            if (l ~ /^[A-Za-z0-9_\/-]+[[:space:]]*:/) { exit }
          }
        }
      ')"
    fi

    if [[ -z "$raw_val" ]]; then
      issues_for_file+=("$key (missing)")
      continue
    fi

    case "$key" in
      Status)
        case "$raw_val" in
          Draft|Proposed|Accepted|Active|Superseded|Deprecated) ;;
          *) issues_for_file+=("Status='$raw_val' (invalid enum)") ;;
        esac
        ;;
      Created|Updated)
        if ! printf '%s' "$raw_val" \vert{} grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'; then
          issues_for_file+=("$key='$raw_val' (expected YYYY-MM-DD)")
        elif ! date -j -f "%Y-%m-%d" "$raw_val" "+%Y-%m-%d" >/dev/null 2>&1; then
          issues_for_file+=("$key='$raw_val' (invalid calendar date)")
        elif [[ "$key" == "Created" ]]; then
          created_val="$raw_val"
        elif [[ "$key" == "Updated" ]]; then
          updated_val="$raw_val"
        fi
        ;;
    esac
  done

  if [[ -n "$created_val" && -n "$updated_val" && "$updated_val" < "$created_val" ]]; then
    issues_for_file+=("Updated='$updated_val' < Created='$created_val'")
  fi

  # Extract Governing Links value(s) from fm_block (single-line, comma-separated, or YAML list lines)
  gov_raw="$(printf '\%s\n' "$fm_block" | awk '
    BEGIN { capture = 0; out = "" }
    {
      line = $0
      lower = tolower(line)
      sub(/^[[:space:]-]*/, "", lower)
      if (!capture) {
        if (lower ~ /^governing[[:space:]]+links[[:space:]]*:/) {
          idx = index(line, ":")
          val = (idx > 0) ? substr(line, idx + 1) : ""
          gsub(/^[[:space:]]+|[[:space:]]+$/, "", val)
          if (val != "") out = out "\n" val
          capture = 1
        }
      } else {
        if (line ~ /^[[:space:]]+-/ || line ~ /^[[:space:]]{2,}[^[:space:]]/) {
          gsub(/^[[:space:]-]+|[[:space:]]+$/, "", line)
          if (line != "") out = out "\n" line
        } else {
          capture = 0
        }
      }
    }
    END { print out }
  ')"

  doc_dir="$(dirname "$full_path")"
  typeset -A seen_missing_links
  seen_missing_links=()

  if [[ -n "${gov_raw//[$' \t\r\n']/}" ]]; then
    normalized_links="$(printf '\%s\n' "$gov_raw" | tr ',' '\n')"
    while IFS= read -r token; do
      clean_tok="$(printf '%s' "$token" \vert{} awk '{ gsub(/^[[:space:]`"\047-]+\vert{}[`"\047[:space:]]+$/, ""); print }')"
      [[ -z "$clean_tok" ]] && continue

      case "$clean_tok" in
        http://*|https://*|mailto:*|\#*) continue ;;
      esac

      link_path="${clean_tok%%#*}"
      [[ -z "$link_path" ]] && continue

      # Only treat as a filesystem path if it contains '/' or a file extension
      if [[ "$link_path" != */* && "$link_path" != *.* ]]; then
        continue
      fi

      candidate_root="$ROOT/${link_path#./}"
      candidate_rel="$doc_dir/${link_path#./}"

      if [[ ! -e "$candidate_root" && ! -e "$candidate_rel" ]]; then
        if [[ -z "${seen_missing_links[$link_path]-}" ]]; then
          seen_missing_links[$link_path]=1
          issues_for_file+=("Governing Links missing path '$link_path'")
        fi
      fi
    done <<< "$normalized_links"
  fi

  # Scan Markdown content outside fenced code blocks for unreplaced <...> placeholders
  placeholder_hits="$(awk '
    BEGIN { in_fence = 0 }
    /^[[:space:]]*```/ { in_fence = !in_fence; next }
    in_fence { next }
    /^[[:space:]]*>/ { next }
    {
      line = $0
      while (match(line, /<[A-Za-z_][A-Za-z0-9_ .-]*>/)) {
        tok = substr(line, RSTART, RLENGTH)
        if (!seen[tok]++) {
          printf "%s%s", (count++ ? ", " : ""), tok
        }
        line = substr(line, RSTART + RLENGTH)
      }
    }
  ' "$full_path")"

  if [[ -n "$placeholder_hits" ]]; then
    issues_for_file+=("unreplaced placeholders [$placeholder_hits]")
  fi

  # STD-LEXICON-001: Check for purged terms and forbidden non-canonical synonyms
  if [[ "$rel_path" != "./docs/standards/canonical-lexicon.md" ]]; then
    lexicon_hits="$(awk '
      BEGIN {
        n = split("matties-room|mattie|taylorzone|scratch-disk|master-image|base-img|clean-copy|template-img|graveyard|attic", terms, "|")
      }
      {
        lower = tolower($0)
        for (i = 1; i <= n; i++) {
          t = terms[i]
          if (index(lower, t) > 0 && !seen[t]++) {
            printf "%s%s", (count++ ? ", " : ""), t
          }
        }
      }
    ' "$full_path")"

    if [[ -n "$lexicon_hits" ]]; then
      issues_for_file+=("STD-LEXICON-001 forbidden terms [$lexicon_hits]")
    fi
  fi

  if (( ${#issues_for_file[@]} > 0 )); then
    DEFICIENT_DOCS=$((DEFICIENT_DOCS + 1))
    joined_issues=""
    for issue_item in "${issues_for_file[@]}"; do
      if [[ -z "$joined_issues" ]]; then
        joined_issues="$issue_item"
      else
        joined_issues="${joined_issues}, ${issue_item}"
      fi
    done
    AUDIT_REPORT+="- $rel_path: $joined_issues"$'\n'
  fi
done

if (( TOTAL_DOCS == 0 )); then
  FRONTMATTER_SUMMARY="No Markdown files found in scan scope."
elif (( DEFICIENT_DOCS == 0 )); then
  FRONTMATTER_SUMMARY="PASS ($TOTAL_DOCS/$TOTAL_DOCS Markdown files pass required front matter, Status, date, Governing Links, placeholder, and STD-LEXICON-001 checks)."
else
  FRONTMATTER_SUMMARY="WARN ($DEFICIENT_DOCS of $TOTAL_DOCS Markdown files have front matter/lint issues):"$'\n'"${AUDIT_REPORT%$'\n'}"
fi

DOC_INDEX_TEXT=""
if (( TOTAL_DOCS > 0 )); then
  DOC_INDEX_TEXT="$(printf '%s\n' "${MD_FILES[@]}")"
else
  DOC_INDEX_TEXT="  (none found)"
fi

PROMPT_PAYLOAD="$(cat <<EOP ## $(date $FRONTMATTER_SUMMARY $GOLDEN_IMG $GOLDEN_STATUS $ROOT & (Generated +"%Y-%m-%dT%H:%M:%SZ")) - -u Audit: Authority Constitution Debian Documentation Front Golden Hierarchy: Image: Lexicon Matter Root: Session Snapshot Status: Trixie Wonderland Workspace> Operating Standard -> Domain Standards -> Policies -> ADRs -> Technical Specifications -> Operational Runbooks -> Evidence Records -> Implementation Guides.
- Existing Governed Docs:
$DOC_INDEX_TEXT

## Session Rules
- Keep each artifact strictly at its proper authority tier.
- Include front matter: Title, Stable ID, Status, Version, Owner/Authority, Created, Updated, and Governing Links.
- Use normative keywords (MUST, MUST NOT, SHOULD, MAY, INFORMATIONAL) and separate normative rules from rationale and non-normative examples.
- Distinguish KNOWN, INFERRED, PROPOSED, and UNKNOWN; never fabricate inspection or test results.
- Reference canonical artifacts and digests rather than duplicating mutable state.

Confirm receipt of this snapshot and ask which document tier, target path, and scope we are building first.
EOP
)"

printf '%s\n' "$PROMPT_PAYLOAD" | pbcopy
echo "Golden Debian Trixie status: $GOLDEN_STATUS"
echo "Front matter audit: ${FRONTMATTER_SUMMARY%%$'\n'*}"
if (( DEFICIENT_DOCS > 0 )); then
  printf '%s\n' "${AUDIT_REPORT%$'\n'}"
fi
echo "Copied dedicated documentation chat start prompt to clipboard (pbcopy)."
