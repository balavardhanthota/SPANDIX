<p align="center">
  <img src=".github/assets/spandix-logo.png" alt="SPANDIX logo" width="100">
</p>

# Contributing to SPANDIX

Thank you for your interest in contributing to **SPANDIX**! Contributions—code, bug reports, UX refinements, tests, and documentation—are welcome.

## Table of Contents

- [How to Contribute](#how-to-contribute)
- [Code of Conduct](#code-of-conduct)
- [Development Setup](#development-setup)
- [Pull Request Process](#pull-request-process)
- [Coding Guidelines](#coding-guidelines)
- [Licensing & Attribution](#licensing--attribution)

---

## How to Contribute

1. **Fork the repository** (`https://github.com/balavardhanthota/SPANDIX`) and clone locally.
2. **Branch from `main`:** `git switch -c feat/your-feature-name`
3. **Make focused, reviewable changes** following the guidelines below.
4. **Update `CHANGELOG.md`** under `## [Unreleased]` (enforced by CI on PRs targeting `main`).
5. **Run tests** locally before submitting a pull request to `main`.

## Code of Conduct

Please read and follow our [Code of Conduct](CODE_OF_CONDUCT.md) in all project interactions.

## Development Setup

- **Requirements:**
  - macOS 14.6 (Sonoma) or later (macOS 15+ recommended)
  - Xcode 16.0 or later (Swift 6.1+ toolchain)
  - MacBook with a notch recommended for physical-notch testing (external / non-notched displays are also supported)
- **Clone & Open:**
  ```sh
  git clone https://github.com/balavardhanthota/SPANDIX.git
  cd SPANDIX
  open DynamicIsland.xcodeproj
  ```
- **Run standalone regression tests:**
  ```sh
  python3 -m unittest discover -s tests -p "test_*.py" -v
  bash tests/run_timer_alert_regression.sh
  ```

## Pull Request Process

- Target the `main` branch.
- Keep PRs scoped and describe the motivation, technical approach, and verification performed.
- Include screenshots or screen recordings for UI changes.
- Ensure CI (`ci.yml` and `validate-changelog.yml`) passes without new warnings or regressions.

## Coding Guidelines

- Follow Swift API Design Guidelines and modern Swift/SwiftUI concurrency patterns (`@MainActor`, `Sendable`, structured `Task` cancellation).
- Do not introduce unnecessary dependencies or bypass macOS security/privacy boundaries.
- Never commit API keys, secrets, `.p12` certificates, `.p8` keys, or Sparkle private keys.
- Preserve existing license headers and add appropriate GPL-3.0 headers on new source files.
- Write unit or regression tests for non-trivial logic changes.

## Licensing & Attribution

SPANDIX is licensed under **GPL-3.0**. All contributions must be compatible with GPL-3.0, and existing upstream copyright notices (`Atoll Contributors`, `boring.notch`, and third-party libraries) must be preserved. See [docs/LICENSING.md](docs/LICENSING.md) for details.
