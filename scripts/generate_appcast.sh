#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TAG="${1:-}"
DMG="${2:-$ROOT/build/Morganizer.dmg}"
OUTPUT="${3:-$ROOT/build/appcast.xml}"
GENERATE_APPCAST="$ROOT/.build/artifacts/sparkle/Sparkle/bin/generate_appcast"

if [[ -z "$TAG" ]]; then
  echo "Usage: $0 <vX.Y.Z> [dmg-path] [appcast-output]"
  exit 1
fi
if [[ ! "$TAG" =~ ^v[0-9] ]]; then
  echo "Release tag must look like v1.2.3. Got: $TAG"
  exit 1
fi
if [[ -z "${SPARKLE_PRIVATE_KEY:-}" ]]; then
  echo "SPARKLE_PRIVATE_KEY is required to sign the update archive and appcast."
  exit 1
fi
if [[ ! -f "$DMG" ]]; then
  echo "DMG not found: $DMG"
  exit 1
fi
if [[ ! -x "$GENERATE_APPCAST" ]]; then
  echo "Sparkle generate_appcast tool not found. Run ./scripts/build.sh first."
  exit 1
fi

PUBLIC_KEY="$(/usr/libexec/PlistBuddy -c 'Print :SUPublicEDKey' "$ROOT/assets/Info.plist")"
if [[ -z "$PUBLIC_KEY" || "$PUBLIC_KEY" == "REPLACE_WITH_SPARKLE_PUBLIC_ED_KEY" ]]; then
  echo "Set SUPublicEDKey in assets/Info.plist to the Sparkle public EdDSA key before releasing."
  exit 1
fi
if [[ ! "$PUBLIC_KEY" =~ ^[A-Za-z0-9+/]+=*$ ]] || (( ${#PUBLIC_KEY} < 40 )); then
  echo "SUPublicEDKey in assets/Info.plist does not look like a Sparkle EdDSA public key."
  exit 1
fi

WORKDIR="$ROOT/build/appcast"
rm -rf "$WORKDIR"
mkdir -p "$WORKDIR"
cp "$DMG" "$WORKDIR/Morganizer.dmg"

DOWNLOAD_PREFIX="https://github.com/golife-ab/morganizer/releases/download/${TAG}/"
printf '%s' "$SPARKLE_PRIVATE_KEY" | "$GENERATE_APPCAST" \
  --ed-key-file - \
  --download-url-prefix "$DOWNLOAD_PREFIX" \
  --link "https://golife.se/morganizer" \
  --maximum-deltas 0 \
  -o "$WORKDIR/appcast.xml" \
  "$WORKDIR"

cp "$WORKDIR/appcast.xml" "$OUTPUT"
echo "Wrote $OUTPUT"
