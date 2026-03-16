#!/bin/bash
# Starts the copilot CLI inside a container.
#
# Network restricted (default):
#   - Copilot container has no direct internet access.
#   - All traffic is routed through tinyproxy with an allowlist.
#   - Copilot runs without mandatory manual approval.
#
# Network unrestricted (restrict.sh off):
#   - Copilot container has full internet access.
#   - A warning is shown and copilot runs in manual-approve mode.
#
# The copilot container is removed when this script exits.
# The proxy is stopped only when the last copilot instance exits.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEVOPS_DIR="$SCRIPT_DIR/devops"
MODE_FILE="$DEVOPS_DIR/.network_mode"

# Read network mode; default to restricted unless explicitly set to "off".
NETWORK_MODE="on"
if [ -f "$MODE_FILE" ] && [ "$(cat "$MODE_FILE")" = "off" ]; then
    NETWORK_MODE="off"
fi

cd "$DEVOPS_DIR"

COMPOSE_RESTRICTED=(docker compose -f docker-compose.yml -f docker-compose.restricted.yml)

cleanup() {
    if [ "${NETWORK_MODE}" != "off" ]; then
        # Our container is already gone (run --rm removes it on exit).
        # Stop the proxy only if no other copilot instances are still running.
        COPILOTS=$("${COMPOSE_RESTRICTED[@]}" ps -q copilot 2>/dev/null | wc -l)
        if [ "${COPILOTS:-0}" -eq 0 ]; then
            "${COMPOSE_RESTRICTED[@]}" stop proxy 2>/dev/null || true
            "${COMPOSE_RESTRICTED[@]}" rm -f proxy 2>/dev/null || true
        fi
    fi
}
trap cleanup EXIT

if [ "${NETWORK_MODE}" != "off" ]; then
    echo "Network: restricted (tinyproxy allowlist)"

    "${COMPOSE_RESTRICTED[@]}" up -d proxy

    echo "Waiting for proxy..."
    ATTEMPT=0
    while ! "${COMPOSE_RESTRICTED[@]}" \
            exec -T proxy bash -c 'echo >/dev/tcp/localhost/8888' 2>/dev/null; do
        ATTEMPT=$((ATTEMPT + 1))
        if [ "${ATTEMPT}" -ge 20 ]; then
            echo "ERROR: Proxy failed to start within the timeout." >&2
            exit 1
        fi
        sleep 1
    done
    echo "Proxy ready."

    "${COMPOSE_RESTRICTED[@]}" \
        run --rm --no-deps -e UMASK="$(umask)" copilot copilot --allow-all

else
    RED='\033[1;31m'
    NC='\033[0m'
    echo ""
    echo -e "${RED}WARNING: Network restrictions are DISABLED.${NC}"
    echo -e "${RED}The copilot has unrestricted internet access.${NC}"
    echo -e "${RED}Running in manual-approve mode.${NC}"
    echo ""

    docker compose run --rm -e UMASK="$(umask)" copilot
fi
