#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release --product PRRadar
bin="$(swift build -c release --show-bin-path)"
app="$PWD/.build/PR Radar.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Resources/Radar.wav Resources/folder-git-2.svg Resources/Lucide-LICENSE.txt "$app/Contents/Resources/"
cp Resources/Info.plist "$app/Contents/"
cp "$bin/PRRadar" "$app/Contents/MacOS/PRRadar"
codesign --force --sign - "$app"
open "$app"
