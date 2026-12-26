# Morganizer — architecture and phased delivery

Bundle ID: `se.golife.morganizer`  
Publisher: GoLife AB (2026)  
License: Source-Available Non-Commercial — see [LICENSE](../LICENSE)

## Goals

- **Clean-room** Swift/SwiftUI implementation using public macOS APIs only.
- **Lean codebase** — target roughly 2,500–5,500 lines total at maturity; small files where practical.
- **Parallel development** — feature teams (or PRs) merge without cross-feature conflicts.
- **Notarization-ready** — Hardened Runtime, entitlements, optional signing/DMG scripts in a later phase.

## Pillar: Core + Shell

Only these areas own shared behavior:

| Area | Responsibility |
|------|----------------|
| `Core/` | `AppDelegate`, menu bar fallback, global hotkey `MRGZ` (`0x4D52475A`), `SMAppService` login item, settings persistence, `MorganizerModule` protocol, `ModuleRegistry` |
| `Island/` | Non-activating floating `NSPanel` aligned to the notch, spring expand/collapse, compact pill + expanded hub, tab switcher over module slots |
| `UI/` | Design tokens, cards, buttons, pills |

Nothing in `Modules/` may implement panel lifecycle or global hotkeys.

## `MorganizerModule` contract

Each feature module conforms to a single protocol (defined in Core), for example:

- `id`, `title`, `systemImage`
- `isEnabled` (backed by shared settings keys owned by Core)
- Optional **compact** view for the collapsed pill
- **Expanded** view for the hub content area
- Optional **settings** view surfaced in app Settings
- `start()` / `stop()` for observers, timers, or distributed notifications

`ModuleRegistry` is the **only** place that enumerates modules. Island asks the registry for enabled modules and builds tabs; it does not hard-code feature types.

## Planned feature modules (`Modules/<Feature>/`)

Each row is intended to land in its **own Phase 3 PR** (or agreed split). Modules must not import sibling modules.

| Module | Scope (high level) |
|--------|---------------------|
| **Media** | Now Playing metadata and audio output device switching via public APIs |
| **HUD** | Volume and brightness overlay pill |
| **Clipboard** | Pasteboard history; skip concealed/password types; search, pin, copy, clear |
| **Shelf** | File shelf in the notch; drag-out; Quick Look; sharing via `NSSharingService` |
| **Notes** | Persistent scratchpad |
| **Focus** | Pomodoro or countdown timer; optional next calendar event via EventKit |

**Settings / About** (app-level, not a tab module): GoLife AB 2026 license text, contact `hej@golife.se` only — no donations or telemetry. Updates use Sparkle 2 with `SUPublicEDKey` in Info.plist.

Future examples (e.g. window management) add `Modules/<Name>/` plus one registry entry.

## Repository layout (at maturity)

```
Sources/Morganizer/
  Core/
  Island/
  UI/
  Modules/
    Media/
    HUD/
    ...
assets/          # Info.plist, entitlements, AppIcon (later phase)
scripts/         # build.sh (source discovery), test.sh (later phase)
tests/           # per-module and core tests (later phase)
```

## Phased PR sequence

### Phase 1 (this document set) — **DONE in first PR**

- `LICENSE`, `README.md`, `CONTRIBUTING.md`, `docs/PLAN.md`
- **No Swift**, tests, scripts, or assets.

### Phase 2 — Core + Shell only

- `MorganizerModule`, `ModuleRegistry`, settings store, app entry
- Island panel, animations, tab shell with **placeholder** or empty module list
- `UI/` primitives
- `assets/Info.plist`, entitlements, programmatic icon
- `scripts/build.sh` (auto-discover Swift via `find`), `scripts/test.sh`
- Core/Island unit tests only

**Forbidden in Phase 2:** implementations under `Modules/<Feature>/` beyond stubs if needed for compile-time protocol checks (prefer zero feature folders).

### Phase 3 — Feature modules (parallel-friendly)

One PR per module (recommended order is flexible):

1. Media  
2. HUD  
3. Clipboard  
4. Shelf  
5. Notes  
6. Focus  

Each PR touches only `Modules/<Feature>/`, its test file, and **one** `ModuleRegistry` registration line.

### Phase 4 — Hardening (optional follow-ups)

- Signing/notarization polish, DMG, performance, accessibility audits

## Clean-room audit checklist (every PR)

- [ ] No copied Swift, tests, icons, or keys from external projects
- [ ] `grep` / `git log` free of forbidden third-party product and repo names
- [ ] Feature modules do not import other feature modules
- [ ] LOC and file size stay within agreed lean targets

## Contact

**hej@golife.se**