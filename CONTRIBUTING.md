# Contributing to Morganizer

Thank you for helping build Morganizer for GoLife AB. This project is **clean-room**: do not copy or adapt code, assets, or tests from other macOS utility projects. Implement from Apple documentation and public APIs.

## Development environment

- macOS 14 or later recommended for building and testing (later phases).
- Xcode command-line tools for Swift builds (from Phase 2 onward).
- Git author and committer for this repository: **Anton Isoaho** &lt;anton@golife.se&gt; for GoLife AB work unless maintainers specify otherwise. Do not add `Co-authored-by` trailers for automated agents unless policy changes.

## Architecture rules

### Thin Core and Shell

Shared foundation lives only under:

- `Sources/Morganizer/Core/` — app lifecycle, settings persistence, `MorganizerModule`, `ModuleRegistry`
- `Sources/Morganizer/Island/` — notch-aware floating `NSPanel`, expand/collapse, tab/slot container for modules
- `Sources/Morganizer/UI/` — design tokens and reusable SwiftUI primitives

The Core owns global hotkey signature `0x4D52475A` (`"MRGZ"`), menu-bar fallback, and Launch at Login via `SMAppService`. It does **not** contain feature-specific business logic.

### Isolated feature modules

Each feature is a self-contained folder:

`Sources/Morganizer/Modules/<Feature>/`

Examples: `Media`, `HUD`, `Clipboard`, `Shelf`, `Notes`, `Focus`.

Rules:

1. **Conform to `MorganizerModule`** — provide `id`, `title`, `systemImage`, `isEnabled`, optional compact pill/status view, expanded content, optional settings, and `start()` / `stop()` lifecycle hooks.
2. **No cross-feature imports** — a module must not import or reference types from another module under `Modules/`. Shared UI comes from `UI/`; orchestration from Core/Island only.
3. **One registry entry** — registering a new module means adding it to `ModuleRegistry` in Core (single registration point). Do not wire features from `AppDelegate` or Island directly.
4. **Dedicated tests** — each module has its own test file under `tests/` (e.g. `tests/MediaModuleTests.swift`). Core/Island tests stay separate from feature tests.

### Build discovery

`scripts/build.sh` (Phase 2+) discovers Swift sources automatically (e.g. via `find`). **Do not** hard-code file lists when adding a module; only add the registry entry.

## Pull request workflow

Follow the **phased sequence** in [docs/PLAN.md](docs/PLAN.md):

1. Phase 1 — legal and planning docs only (no Swift).
2. Phase 2 — Core + Shell (no feature modules under `Modules/`).
3. Phase 3+ — one PR per feature module (or small, logical groups agreed with maintainers).

Keep PRs reviewable: prefer files under ~200–250 lines, logical commits in English, and no unrelated changes.

## What we do not accept

- Copied or lightly renamed third-party source, icons, or keys.
- MIT or other licenses contradicting [LICENSE](LICENSE).
- Telemetry or donation links. Sparkle 2 update signing uses the public `SUPublicEDKey` in Info.plist; never commit the private key.
- Cross-imports between feature modules.
- Product names or references to external inspiration repositories in docs or commits.

## Questions

**hej@golife.se**