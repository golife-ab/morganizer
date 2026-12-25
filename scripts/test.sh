#!/bin/zsh
# Compiles Morganizer sources with each test entry point and runs it.
set -eu
cd "$(dirname "$0")/.."
TEST_DIR=$(mktemp -d /tmp/morganizer-tests.XXXXXX)
trap 'rm -rf "$TEST_DIR"' EXIT
SOURCES=( Sources/Morganizer/**/*.swift(N) )
SOURCES=(${SOURCES:#Sources/Morganizer/Entry/main.swift})
for t in ActivitiesTests DropTests StatsTests LightTests RecentTests NotesTests QuickShareTests SpacesTests ShelfTests SecondPlayerTests GlassTests; do
  mkdir -p "$TEST_DIR/$t"
  cp "tests/$t.swift" "$TEST_DIR/$t/main.swift"
  echo "==> $t"
  swiftc -O -swift-version 5 -module-name Morganizer -target "$(uname -m)-apple-macosx14.0" \
    "${SOURCES[@]}" "$TEST_DIR/$t/main.swift" -o "$TEST_DIR/$t/run"
  "$TEST_DIR/$t/run" || exit 1
done