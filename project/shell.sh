#!/bin/bash
# Opens a root shell in a fresh copilot container.
# The container is removed on exit.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR/devops"

exec docker compose run --rm --no-deps --user root copilot bash
