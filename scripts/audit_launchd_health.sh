#!/usr/bin/env zsh
set -euo pipefail

UID_NUM=$(id -u)

echo "[*] Auditing loaded launchd non-Apple services, plist paths, operational status, and stderr logs..."
echo ""
printf "%-8s %-8s %-45s %-35s\n" "PID" "STATUS" "LABEL" "PLIST PATH"
printf "%s\n" "------------------------------------------------------------------------------------------------------------------------"

launchctl list | awk 'NR > 1 {print $1, $2, $3}' | while read -r pid exit_status label; do
    # Filter out Apple built-in daemons and agents
    [[ "$label" =~ ^com\.apple\. ]] && continue

    plist_path="N/A"
    
    # 1. Resolve plist path via launchctl print or standard directories
    print_out=$(launchctl print "gui/${UID_NUM}/${label}" 2>/dev/null || true)
    if [[ -n "$print_out" ]]; then
        found_path=$(echo "$print_out" | grep -E '^\s*path\s*=' | head -n1 | sed -E 's/.*path = //')
        [[ -n "$found_path" ]] && plist_path="$found_path"
    else
        print_out=$(launchctl print "system/${label}" 2>/dev/null || true)
        if [[ -n "$print_out" ]]; then
            found_path=$(echo "$print_out" | grep -E '^\s*path\s*=' | head -n1 | sed -E 's/.*path = //')
            [[ -n "$found_path" ]] && plist_path="$found_path"
        else
            for search_dir in "$HOME/Library/LaunchAgents" "/Library/LaunchAgents" "/Library/LaunchDaemons"; do
                if [[ -f "${search_dir}/${label}.plist" ]]; then
                    plist_path="${search_dir}/${label}.plist"
                    break
                fi
            done
        fi
    fi

    printf "%-8s %-8s %-45s %-35s\n" "$pid" "$exit_status" "$label" "$plist_path"

    # 2. If exit_status is non-zero, inspect plist for StandardErrorPath and tail recent logs
    if [[ "$exit_status" != "0" && "$exit_status" != "-" ]]; then
        echo "    └── [!] Non-zero exit status detected ($exit_status). Investigating logs..."
        
        if [[ -f "$plist_path" ]]; then
            # Extract StandardErrorPath from plist using plutil or grep fallback
            stderr_path=$(plutil -p "$plist_path" 2>/dev/null | grep -A1 "StandardErrorPath" | tail -n1 | awk -F'"' '{print $2}')
            
            if [[ -z "$stderr_path" ]]; then
                stderr_path=$(grep -A1 "StandardErrorPath" "$plist_path" 2>/dev/null | tail -n1 | sed -E 's/.*<string>(.*)<\/string>.*/\1/')
            fi

            if [[ -n "$stderr_path" && -f "$stderr_path" ]]; then
                echo "        Recent stderr (${stderr_path}):"
                tail -n 5 "$stderr_path" | sed 's/^/            /'
            else
                default_log="$HOME/Library/Logs/${label}.err"
                if [[ -f "$default_log" ]]; then
                    echo "        Recent stderr (${default_log}):"
                    tail -n 5 "$default_log" | sed 's/^/            /'
                else
                    echo "        [i] No explicit StandardErrorPath configured or log file not found."
                fi
            fi
        else
            echo "        [i] Plist path unresolvable on disk for log inspection."
        fi
        echo ""
    fi
done

echo ""
echo "[+] Health audit complete."
