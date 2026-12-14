#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="$PWD/.build/PR Radar.app"
./scripts/build-app.sh "$app"
codesign --force --sign - "$app"
open "$app"
