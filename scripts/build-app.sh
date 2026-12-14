#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

app="${1:?usage: scripts/build-app.sh <output.app> [swift build options]}"
shift
swift build -c release --product PRRadar "$@"
bin="$(swift build -c release --show-bin-path "$@")"

mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp -X Resources/Info.plist "$app/Contents/"
cp -X Resources/PRRadar.icns Resources/Radar.wav Resources/Lucide/*.svg \
    Resources/Lucide-LICENSE.txt "$app/Contents/Resources/"
cp -X "$bin/PRRadar" "$app/Contents/MacOS/PRRadar"
