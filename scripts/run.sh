#!/bin/sh
# Build and launch Bilderwald in a simulator. Extra arguments are passed to the app, e.g.:
#   scripts/run.sh "iPad Pro 13-inch (M5)" -demoScreen memory
set -e
cd "$(dirname "$0")/.."
DEVICE="${1:-iPhone 18 Pro}"
[ $# -gt 0 ] && shift
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
xcodebuild -project Bilderwald.xcodeproj -scheme Bilderwald -destination "platform=iOS Simulator,name=$DEVICE" \
    -derivedDataPath build/DerivedData -quiet build
xcrun simctl boot "$DEVICE" 2>/dev/null || true
xcrun simctl install "$DEVICE" build/DerivedData/Build/Products/Debug-iphonesimulator/Bilderwald.app
xcrun simctl terminate "$DEVICE" de.pluralog.Bilderwald 2>/dev/null || true
xcrun simctl launch "$DEVICE" de.pluralog.Bilderwald "$@"
