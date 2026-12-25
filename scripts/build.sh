#!/bin/zsh
# Build Morganizer (GoLife AB) — native swiftc pipeline, no .xcodeproj.
#
# Usage:
#   ./scripts/build.sh              → build/Morganizer.app (ad hoc or local identity)
#   ./scripts/build.sh release        → signed universal app + dist/Morganizer.dmg
#
# Release / notarization (optional, requires Apple Developer account):
#   export MORGANIZER_SIGN_IDENTITY="Developer ID Application: GoLife AB (TEAMID)"
#   export MORGANIZER_NOTARY_PROFILE="morganizer-notary"   # notarytool keychain profile
#   ./scripts/build.sh release
#
# Local stable identity (keeps TCC permissions across rebuilds):
#   Create "Morganizer Self-Signed" in Keychain Access; build uses it automatically.
set -e
cd "$(dirname "$0")/.."
ROOT="$(pwd)"
BUILD="$ROOT/build"
APP="$BUILD/Morganizer.app"
SOURCES=( "$ROOT"/Sources/Morganizer/**/*.swift(N) )
RELEASE=false
[[ "${1:-}" == "release" ]] && RELEASE=true

echo "==> Cleaning"
rm -rf "$BUILD"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "==> Building MediaRemote adapter helper"
ADAPTER="$ROOT/third_party/mediaremote-adapter"
if [ ! -f "$ADAPTER/CMakeLists.txt" ]; then
  git -C "$ROOT" submodule update --init --recursive
fi
STAGE_ADAPTER="$ROOT/assets/adapter"
mkdir -p "$STAGE_ADAPTER"
if [ ! -d "$ADAPTER/build/MediaRemoteAdapter.framework" ]; then
  ( cd "$ADAPTER" && mkdir -p build && cd build \
    && cmake .. -DCMAKE_BUILD_TYPE=Release > /dev/null \
    && cmake --build . > /dev/null )
fi
cp "$ADAPTER/bin/mediaremote-adapter.pl" "$STAGE_ADAPTER/"
cp -R "$ADAPTER/build/MediaRemoteAdapter.framework" "$STAGE_ADAPTER/"
cp "$ADAPTER/build/MediaRemoteAdapterTestClient" "$STAGE_ADAPTER/"

echo "==> Compiling Swift (${#SOURCES[@]} sources)"
for ARCH in arm64 x86_64; do
  swiftc -O -swift-version 5 -module-name Morganizer \
    -target "$ARCH-apple-macosx14.0" \
    -o "$BUILD/Morganizer-$ARCH" "${SOURCES[@]}"
  strip -STx "$BUILD/Morganizer-$ARCH"
done
lipo -create "$BUILD/Morganizer-arm64" "$BUILD/Morganizer-x86_64" -output "$APP/Contents/MacOS/Morganizer"

echo "==> App icon & Info.plist"
ICONSET="$BUILD/AppIcon.iconset"
mkdir -p "$ICONSET"
for spec in 16:icon_16x16 32:icon_16x16@2x 32:icon_32x32 64:icon_32x32@2x 128:icon_128x128 256:icon_128x128@2x 256:icon_256x256 512:icon_256x256@2x 512:icon_512x512 1024:icon_512x512@2x; do
  sips -z ${spec%%:*} ${spec%%:*} "$ROOT/assets/AppIcon.png" --out "$ICONSET/${spec##*:}.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
cp "$ROOT/assets/Info.plist" "$APP/Contents/Info.plist"
plutil -lint "$APP/Contents/Info.plist"

echo "==> Bundling resources"
cp "$STAGE_ADAPTER/mediaremote-adapter.pl" "$APP/Contents/Resources/"
cp -R "$STAGE_ADAPTER/MediaRemoteAdapter.framework" "$APP/Contents/Resources/"
cp "$STAGE_ADAPTER/MediaRemoteAdapterTestClient" "$APP/Contents/Resources/"
cp "$ADAPTER/LICENSE" "$APP/Contents/Resources/MediaRemoteAdapter-LICENSE"
cp "$ROOT/third_party/skylight-reference/LICENSE" "$APP/Contents/Resources/SkyLightWindow-LICENSE"
cp "$ROOT/LICENSE" "$APP/Contents/Resources/LICENSE"

echo "==> App Intents metadata (optional)"
if xcrun --find appintentsmetadataprocessor >/dev/null 2>&1; then
  XCODE_VER=$(xcodebuild -version 2>/dev/null | head -1 | awk '{print $2}')
  META_ARGS=( --module-name Morganizer --platform-family macOS --deployment-target 14.0
    --target-triple arm64-apple-macosx14.0 --sdk-root "$(xcrun --show-sdk-path)"
    --toolchain-dir "$(xcode-select -p)/Toolchains/XcodeDefault.xctoolchain"
    --binary-file "$APP/Contents/MacOS/Morganizer" --output "$APP/Contents/Resources" )
  [[ -n "$XCODE_VER" ]] && META_ARGS+=( --xcode-version "$XCODE_VER" )
  xcrun appintentsmetadataprocessor "${META_ARGS[@]}" --source-files "${SOURCES[@]}" 2>/dev/null \
    || echo "App Intents metadata skipped; morganizer:// URLs still work."
fi

sign_target() {
  local target="$1" entitlements="$2"
  local identity="${MORGANIZER_SIGN_IDENTITY:-}"
  if [[ -n "$identity" ]]; then
    if [[ -n "$entitlements" ]]; then
      codesign --force --options runtime --entitlements "$entitlements" \
        --sign "$identity" --timestamp "$target"
    else
      codesign --force --options runtime --sign "$identity" --timestamp "$target"
    fi
  elif security find-identity -p codesigning 2>/dev/null | grep -q "Morganizer Self-Signed"; then
    if [[ -n "$entitlements" ]]; then
      codesign --force --entitlements "$entitlements" --sign "Morganizer Self-Signed" --timestamp=none "$target"
    else
      codesign --force --sign "Morganizer Self-Signed" --timestamp=none "$target"
    fi
  else
    codesign --force --sign - --timestamp=none "$target"
  fi
}

echo "==> Code signing (Hardened Runtime when using Developer ID)"
ENT="$ROOT/assets/Morganizer.entitlements"
sign_target "$APP/Contents/Resources/MediaRemoteAdapter.framework" ""
sign_target "$APP/Contents/Resources/MediaRemoteAdapterTestClient" ""
sign_target "$APP" "$ENT"
codesign -v --deep --strict "$APP" 2>/dev/null || codesign -v --deep "$APP"

if $RELEASE; then
  [[ -n "${MORGANIZER_SIGN_IDENTITY:-}" ]] || { echo "release requires MORGANIZER_SIGN_IDENTITY"; exit 1; }
  DIST="$ROOT/dist"
  STAGE="$DIST/stage"
  DMG="$ROOT/dist/Morganizer.dmg"
  rm -rf "$DIST"
  mkdir -p "$STAGE"
  cp -R "$APP" "$STAGE/Morganizer.app"
  ln -sfn /Applications "$STAGE/Applications"
  hdiutil create -ov -volname "Morganizer" -srcfolder "$STAGE" -format UDZO "$DMG"
  rm -rf "$STAGE"
  echo "==> Release DMG: $DMG"
  if [[ -n "${MORGANIZER_NOTARY_PROFILE:-}" ]]; then
    echo "==> Notarizing (notarytool)"
    xcrun notarytool submit "$DMG" --keychain-profile "$MORGANIZER_NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
    echo "==> Stapled: $DMG"
  fi
  if [[ -f "$HOME/.morganizer/update-signing-key" ]]; then
    swift "$ROOT/scripts/sign_update.swift" sign "$DMG" > "$DMG.sig"
    echo "==> Update signature: $DMG.sig"
  fi
fi

echo "==> Done: $APP"
ls -lh "$APP/Contents/MacOS/Morganizer"