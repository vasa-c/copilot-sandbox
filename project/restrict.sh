#!/bin/bash
# Manage the network restriction mode for the copilot container.
#
# Usage:
#   restrict.sh on      Enable restrictions (tinyproxy allowlist, default).
#   restrict.sh off     Disable restrictions (direct internet access).
#   restrict.sh status  Show current mode.
#
# Changes take effect the next time copilot.sh is launched.
# If copilot is already running, exit and relaunch it.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEVOPS_DIR="$SCRIPT_DIR/devops"
MODE_FILE="$DEVOPS_DIR/.network_mode"

usage() {
    echo "Usage: $(basename "$0") on|off|status" >&2
    exit 1
}

[ $# -eq 1 ] || usage

case "$1" in
    on)
        echo "on" > "$MODE_FILE"
        echo "Network restrictions enabled."
        echo "Restart copilot.sh for the change to take effect."
        ;;
    off)
        echo "off" > "$MODE_FILE"
        echo "Network restrictions disabled."
        echo "Restart copilot.sh for the change to take effect."
        # Stop proxy if it is currently running.
        cd "$DEVOPS_DIR"
        docker compose -f docker-compose.yml -f docker-compose.restricted.yml \
            stop proxy 2>/dev/null || true
        ;;
    status)
        if [ -f "$MODE_FILE" ]; then
            MODE=$(cat "$MODE_FILE")
        else
            MODE="on (default, file not yet created)"
        fi
        echo "Network mode: ${MODE}"
        ;;
    *)
        usage
        ;;
esac
