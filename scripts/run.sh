#!/bin/sh
set -e
cd "$(dirname "$0")/.."
scripts/build-app.sh
pkill -x THExplorer 2>/dev/null && sleep 1 || true
open "build/Windows Explorer.app"
