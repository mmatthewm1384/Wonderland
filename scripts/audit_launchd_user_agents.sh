#!/usr/bin/env zsh
set -euo pipefail

echo "[*] Auditing loaded launchd services (excluding Apple system agents)..."
echo ""

# launchctl list header: PID    Status    Label
# We use awk to parse columns and filter out com.apple namespaces
launchctl list | awk '
    NR == 1 { 
        print "PID\tSTATUS\tLABEL"
        print "------------------------------------------------------------"
        next 
    }
    {
        pid = $1
        status = $2
        label = $3
        
        # Filter out Apple built-in daemons/agents
        if (label !~ /^com\.apple\./) {
            print pid "\t" status "\t" label
        }
    }
' | column -t -s $'\t'

echo ""
echo "[+] Audit complete."
