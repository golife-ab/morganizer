#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT/build"
APP="$BUILD_DIR/Morganizer.app"
MACOS="$APP/Contents/MacOS"
RESOURCES="$APP/Contents/Resources"
ENTITLEMENTS="$ROOT/assets/Morganizer.entitlements"
INFO_PLIST="$APP/Contents/Info.plist"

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

cp "$ROOT/assets/Info.plist" "$INFO_PLIST"
cp "$ROOT/assets/AppIcon.icns" "$RESOURCES/AppIcon.icns"

VERSION="${MORGANIZER_VERSION:-}"
if [[ -z "$VERSION" && "${GITHUB_REF_TYPE:-}" == "tag" && "${GITHUB_REF_NAME:-}" == v* ]]; then
  VERSION="${GITHUB_REF_NAME#v}"
fi
if [[ -n "$VERSION" ]]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$INFO_PLIST"
  /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $VERSION" "$INFO_PLIST"
fi

SIGN_IDENTITY="${MORGANIZER_SIGN_IDENTITY:-}"
NOTARY_PROFILE="${MORGANIZER_NOTARY_PROFILE:-}"
NOTARY_KEYCHAIN="${MORGANIZER_NOTARY_KEYCHAIN:-}"

notary_submit() {
  local artifact="$1"
  local args=(submit "$artifact" --keychain-profile "$NOTARY_PROFILE" --wait)
  if [[ -n "$NOTARY_KEYCHAIN" ]]; then
    args+=(--keychain "$NOTARY_KEYCHAIN")
  fi
  xcrun notarytool "${args[@]}"
}

if [[ -n "$SIGN_IDENTITY" ]]; then
  codesign --force --sign "$SIGN_IDENTITY" --options runtime --timestamp \
    --entitlements "$ENTITLEMENTS" \
    "$APP"

  if [[ -n "$NOTARY_PROFILE" ]]; then
    ZIP="$BUILD_DIR/Morganizer.zip"
    rm -f "$ZIP"
    ditto -c -k --keepParent "$APP" "$ZIP"
    notary_submit "$ZIP"
    rm -f "$ZIP"
    xcrun stapler staple "$APP"
  fi

  DMG="$BUILD_DIR/Morganizer.dmg"
  rm -f "$DMG"
  hdiutil create -volname "Morganizer" -srcfolder "$APP" -ov -format UDZO "$DMG"
  codesign --force --sign "$SIGN_IDENTITY" --timestamp "$DMG"

  if [[ -n "$NOTARY_PROFILE" ]]; then
    notary_submit "$DMG"
    xcrun stapler staple "$DMG"
  fi
else
  codesign --force --sign - "$APP"
fi

echo "Built $APP"
