# Morganizer

**A Dynamic Island for your Mac** — by [GoLife AB](https://golife.se).

Morganizer turns the top of your screen into a living island: now playing, your day, clipboard, files, focus, HUDs, and more. On MacBooks with a notch it wraps the camera; on other Macs it draws a virtual notch in the same place.

Bundle ID: `se.golife.morganizer` · macOS 14+ · Apple silicon & Intel · Native Swift/SwiftUI + AppKit · No Xcode project required.

## Requirements

- macOS 14 or later
- Xcode **Command Line Tools** (Swift compiler, `iconutil`, `codesign`)
- **CMake** (for the bundled mediaremote-adapter helper)

## Build and run

```sh
git submodule update --init --recursive   # mediaremote-adapter
./scripts/build.sh                          # → build/Morganizer.app
open build/Morganizer.app
```

Optional: `./scripts/test.sh` runs Morganizer unit and integration test suites.

### Signing and notarization

| Mode | Command |
|------|---------|
| **Local dev** | `./scripts/build.sh` — ad hoc sign, or “Morganizer Self-Signed” if that identity exists in your keychain |
| **Release** | `MORGANIZER_SIGN_IDENTITY="Developer ID Application: …" ./scripts/build.sh release` → `dist/Morganizer.dmg` |

Release builds require a Developer ID application certificate. Every binary is signed with **Hardened Runtime** (`--options runtime`) using `assets/Morganizer.entitlements` (Apple Events automation only—no App Sandbox, which matches typical menu-bar utilities).

Optional notarization after the DMG is built:

```sh
export MORGANIZER_NOTARY_PROFILE="morganizer-notary"   # xcrun notarytool store-credentials …
./scripts/build.sh release
```

`build.sh` submits the DMG with `notarytool`, waits, then `stapler staple`. Some features rely on private macOS APIs that can stop working after OS updates; they fail gracefully and do not use entitlement exceptions that would block notarization.

## Features

| Area | What you get |
|------|----------------|
| **Now Playing** | Artwork, source badge, waveform, scrub, volume, output picker, skip gestures |
| **Today** | Next meeting, join links, countdown, alerts, Live Activities |
| **Clipboard** | History window (⌃⌥V), search, previews, pin |
| **Undo** | Restore recent closes and file mistakes (⌃⌥Z) |
| **Focus** | Timers with menu-bar ring |
| **Drop** | Nearby Share to Windows, Quick Share to Android, download links, Bluetooth |
| **Shelf** | Stash files on the island |
| **Notes** | Floating note (⌃⌥N), optional Apple Notes sync |
| **Desktops** | Space grid (optional in Settings) |
| **Devices** | AirPods / Bluetooth batteries and connect |
| **Privacy** | Auto-hide sensitive content when sharing |
| **Lock screen** | Now playing / focus card on lock screen |
| **HUDs** | Volume, brightness, charging in the island |
| **Settings & tour** | Island style, permissions, shortcuts (`morganizer://` URLs) |

## Permissions

On first use Morganizer may ask for:

- **Accessibility** — iPhone Live Activities mirroring, some integrations
- **Calendar** — Today / meetings
- **Bluetooth** — devices and Drop
- **Local network** — Drop discovery
- **Automation (Apple Events)** — media control, Finder undo, Notes

## Project layout

Sources live under `Sources/Morganizer/` in single-responsibility folders (`Island/`, `Media/`, `Drop/`, `Clipboard/`, …). There is no `.xcodeproj`; `scripts/build.sh` invokes `swiftc` directly for a lightweight native build.

Bundled third-party licenses (for example mediaremote-adapter and SkyLight reference material) are copied into the app bundle at build time.

## License

Copyright (c) 2026 **GoLife AB**.

Morganizer is distributed under the **Source-Available Non-Commercial License** in [LICENSE](LICENSE). You may read, build, modify, and use it for **personal and non-commercial** purposes. **Commercial use, resale, or redistribution as a commercial product or service** is reserved to GoLife AB. Commercial licensing: **hej@golife.se**.