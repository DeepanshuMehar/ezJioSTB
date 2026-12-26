#!/usr/bin/env bash
# Wrapper for Linux TR-069 ADB Unlocker + 1st Breakthrough Toolkit
set -euo pipefail
FORK_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec bash "$FORK_ROOT/adb_unlock/unlock_adb.sh" "$@"
