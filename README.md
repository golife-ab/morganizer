# Morganizer

**Morganizer** (`se.golife.morganizer`) is a modular macOS menu-bar utility by [GoLife AB](https://golife.se). It presents a compact floating island near the display notch with an expandable hub. Independent feature modules plug into a thin core without coupling to one another.

This repository is **clean-room**: all implementation is written from first principles using Apple documentation and public macOS APIs only.

## Status

The project is being delivered in **phased pull requests**. Phase 1 establishes licensing, contribution rules, and the architecture plan. Application code lands in later phases; see [docs/PLAN.md](docs/PLAN.md).

## License

The software is distributed under the **GoLife AB Source-Available Non-Commercial License** (2026). See [LICENSE](LICENSE). Use is permitted for personal, non-commercial purposes. Commercial use requires a separate agreement with GoLife AB. Questions: **hej@golife.se**.

There is no MIT license, donation flow, telemetry, or third-party update channel in this product.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. Feature work must respect the Core versus `Modules/<Feature>/` boundaries and the `MorganizerModule` contract described in [docs/PLAN.md](docs/PLAN.md).

## Roadmap

High-level phases and module list: [docs/PLAN.md](docs/PLAN.md).