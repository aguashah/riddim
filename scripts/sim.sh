#!/bin/zsh
# Build, install and launch on the simulator in build/udid. Extra args go to the app, e.g. scripts/sim.sh -demoData -tabGrooves
set -e
cd "$(dirname "$0")/.."
U=$(cat build/udid)
xcrun simctl boot $U 2>/dev/null || true
xcodebuild -project Riddim.xcodeproj -scheme Riddim -destination "id=$U" -derivedDataPath build/dd build -quiet 2>&1 | grep -E "error|warning: [^M]" || true
xcrun simctl install $U build/dd/Build/Products/Debug-iphonesimulator/Riddim.app
xcrun simctl terminate $U com.slicingreaper.riddim 2>/dev/null || true
xcrun simctl launch $U com.slicingreaper.riddim "$@" >/dev/null
