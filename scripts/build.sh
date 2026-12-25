#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT/build"
APP="$BUILD_DIR/Morganizer.app"
MACOS="$APP/Contents/MacOS"
RESOURCES="$APP/Contents/Resources"

mkdir -p "$MACOS" "$RESOURCES"

if [[ ! -f "$ROOT/assets/AppIcon.icns" ]]; then
  swift "$ROOT/scripts/generate_icon.swift"
fi

SOURCES=()
while IFS= read -r line; do
  SOURCES+=("$line")
done < <(find "$ROOT/Sources/Morganizer" -name '*.swift' -type f | sort)

FRAMEWORKS=(
  -framework AppKit
  -framework SwiftUI
  -framework Carbon
  -framework ServiceManagement
  -framework QuartzCore
  -framework Combine
  -framework CoreAudio
  -framework AudioToolbox
  -framework IOKit
  -framework Quartz
  -framework ApplicationServices
)

swiftc \
  -O \
  -whole-module-optimization \
  "${SOURCES[@]}" \
  -o "$MACOS/Morganizer" \
  "${FRAMEWORKS[@]}"

cp "$ROOT/assets/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/assets/AppIcon.icns" "$RESOURCES/AppIcon.icns"

SIGN_IDENTITY="${MORGANIZER_SIGN_IDENTITY:-}"
if [[ -n "$SIGN_IDENTITY" ]]; then
  codesign --force --sign "$SIGN_IDENTITY" --options runtime --timestamp \
    --entitlements "$ROOT/assets/Morganizer.entitlements" \
    "$MACOS/Morganizer"
  codesign --force --sign "$SIGN_IDENTITY" --options runtime --timestamp "$APP"

  DMG="$BUILD_DIR/Morganizer.dmg"
  rm -f "$DMG"
  hdiutil create -volname "Morganizer" -srcfolder "$APP" -ov -format UDZO "$DMG"
  codesign --sign "$SIGN_IDENTITY" --timestamp "$DMG"

  NOTARY_PROFILE="${MORGANIZER_NOTARY_PROFILE:-}"
  if [[ -n "$NOTARY_PROFILE" ]]; then
    xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
  fi
fi

echo "Built $APP"