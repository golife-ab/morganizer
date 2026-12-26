# Morganizer

**Morganizer** (`se.golife.morganizer`) is a modular macOS menu-bar utility by [GoLife AB](https://golife.se). Learn more and download at [golife.se/morganizer](https://golife.se/morganizer).

This repository is **clean-room**: all implementation is written from first principles using Apple documentation and public macOS APIs only.

## Status

The project is being delivered in **phased pull requests**. Phase 1 establishes licensing, contribution rules, and the architecture plan. Application code lands in later phases; see [docs/PLAN.md](docs/PLAN.md).

## License

The software is distributed under the **GoLife AB Source-Available Non-Commercial License** (2026). See [LICENSE](LICENSE). Use is permitted for personal, non-commercial purposes. Commercial use requires a separate agreement with GoLife AB. Questions: **hej@golife.se**.

There is no MIT license, donation flow, or telemetry in this product. Application updates are delivered with Sparkle 2 from the signed GitHub Releases feed.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. Feature work must respect the Core versus `Modules/<Feature>/` boundaries and the `MorganizerModule` contract described in [docs/PLAN.md](docs/PLAN.md).

## Roadmap

High-level phases and module list: [docs/PLAN.md](docs/PLAN.md).