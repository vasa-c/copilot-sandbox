#!/bin/bash
set -e

if [ -n "${UMASK:-}" ]; then
    umask "${UMASK}"
fi

exec "$@"
