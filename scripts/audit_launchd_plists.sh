#!/usr/bin/env zsh
set -euo pipefail

UID_NUM=$(id -u)

echo "[*] Auditing loaded launchd non-Apple services, plist paths, and operational status..."
echo ""
printf "%-8s %-8s %-45s %-35s %s\n" "PID" "STATUS" "LABEL" "PLIST PATH" "DOMAIN"
printf "%s\n" "----------------------------------------------------------------------------------------------------------------------------------------"

launchctl list | awk 'NR > 1 {print $1, $2, $3}' | while read -r pid exit_status label; do
    # Filter out Apple built-in daemons and agents
    [[ "$label" =~ ^com\.apple\. ]] && continue

    plist_path="N/A"
    domain_type="gui"

    # 1. Query user GUI domain
    print_out=$(launchctl print "gui/${UID_NUM}/${label}" 2>/dev/null || true)
    if [[ -n "$print_out" ]]; then
        domain_type="gui/${UID_NUM}"
        found_path=$(echo "$print_out" | grep -E '^\s*path\s*=' | head -n1 | sed -E 's/.*path = //')
        [[ -n "$found_path" ]] && plist_path="$found_path"
    else
        # 2. Query system domain
        print_out=$(launchctl print "system/${label}" 2>/dev/null || true)
        if [[ -n "$print_out" ]]; then
            domain_type="system"
            found_path=$(echo "$print_out" | grep -E '^\s*path\s*=' | head -n1 | sed -E 's/.*path = //')
            [[ -n "$found_path" ]] && plist_path="$found_path"
        else
            # 3. Fallback file-system search across standard launch directories
            for search_dir in "$HOME/Library/LaunchAgents" "/Library/LaunchAgents" "/Library/LaunchDaemons"; do
                if [[ -f "${search_dir}/${label}.plist" ]]; then
                    plist_path="${search_dir}/${label}.plist"
                    break
                fi
            done
        fi
    fi

    printf "%-8s %-8s %-45s %-35s %s\n" "$pid" "$exit_status" "$label" "$plist_path" "$domain_type"
done

echo ""
echo "[+] Audit complete."
