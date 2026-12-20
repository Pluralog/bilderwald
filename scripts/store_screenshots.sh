#!/bin/sh
# Takes the App Store screenshots in German and English on the iPhone 6.9" and iPad 13" simulators.
# Output: AppStore/screenshots/<language>/<iPhone-6.9|iPad-13>/NN-name.png
#   scripts/store_screenshots.sh            # all
#   scripts/store_screenshots.sh iPad-13    # one device
set -e
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
APP_ID=de.pluralog.Bilderwald

xcodebuild -project Bilderwald.xcodeproj -scheme Bilderwald -destination "generic/platform=iOS Simulator" \
    -derivedDataPath build/DerivedData -quiet build
APP=build/DerivedData/Build/Products/Debug-iphonesimulator/Bilderwald.app

# Scenes: file name, seconds to wait, launch arguments
scenes() {
    echo "01-start|6|"
    echo "02-puzzle|6|-demoScreen puzzle -demoAnimal tawny-owl -puzzleLevel 1 -demoProgress 0.5"
    echo "03-puzzle-done|8|-demoScreen puzzle -demoAnimal lynx -puzzleLevel 0 -demoSolve YES"
    echo "04-pairs|6|-demoScreen memory -memoryLevel 2 -demoProgress 0.5"
    echo "05-pairs-done|9|-demoScreen memory -memoryLevel 1 -demoSolve YES"
    echo "06-good-night|6|-demoScreen bedtime"
}

shoot() {
    folder=$1 device=$2
    xcrun simctl boot "$device" 2>/dev/null || true
    xcrun simctl bootstatus "$device" -b >/dev/null
    xcrun simctl install "$device" "$APP"
    for lang in de en; do
        out="AppStore/screenshots/$lang/$folder"
        mkdir -p "$out"
        scenes | while IFS='|' read -r name wait args; do
            xcrun simctl terminate "$device" $APP_ID 2>/dev/null || true
            # Narrator off, play time reset, language fixed; the rest comes from the scene.
            # shellcheck disable=SC2086
            xcrun simctl launch "$device" $APP_ID -AppleLanguages "($lang)" -appLanguage "$lang" \
                -narratorEnabled NO -playTimeSecondsToday 0 $args >/dev/null
            sleep "$wait"
            xcrun simctl io "$device" screenshot "$out/$name.png" >/dev/null 2>&1
            echo "$out/$name.png"
        done
    done
    xcrun simctl terminate "$device" $APP_ID 2>/dev/null || true
}

case "${1:-all}" in
    iPhone-6.9) shoot iPhone-6.9 "iPhone 18 Pro Max" ;;
    iPad-13) shoot iPad-13 "iPad Pro 13-inch (M5)" ;;
    *) shoot iPhone-6.9 "iPhone 18 Pro Max"; shoot iPad-13 "iPad Pro 13-inch (M5)" ;;
esac
