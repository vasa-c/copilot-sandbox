#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

USER_UID=$(id -u)
USER_GID=$(id -g)

echo "Building images with UID=${USER_UID} GID=${USER_GID}"

COPILOT_UID="${USER_UID}" COPILOT_GID="${USER_GID}" \
    docker compose -f docker-compose.yml -f docker-compose.restricted.yml build
