<p align="center">
  <img src=".github/assets/spandix-logo.png" alt="SPANDIX logo" width="112">
</p>

<h1 align="center">SPANDIX</h1>

<p align="center"><strong>Your Mac. More Alive.</strong></p>

<p align="center">
  Native macOS productivity &amp; dynamic notch utility built in Swift and SwiftUI.
</p>

<p align="center">
  <a href="https://github.com/balavardhanthota/SPANDIX/releases"><img src="https://img.shields.io/github/v/release/balavardhanthota/SPANDIX?style=flat-square&label=release&color=1f2937" alt="Latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-3b82f6?style=flat-square" alt="GPL-3.0 License"></a>
  <a href="https://github.com/balavardhanthota/SPANDIX/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/balavardhanthota/SPANDIX/ci.yml?branch=main&style=flat-square&label=CI" alt="CI Status"></a>
</p>

---

## Overview

**SPANDIX** transforms the MacBook notch—and external or non-notched displays—into an intelligent, responsive workspace for media, live activities, timers, system HUDs, and quick utilities.

SPANDIX is an independent derivative project built on [Atoll](https://github.com/Ebullioscopic/Atoll) and [boring.notch](https://github.com/TheBoredTeam/boring.notch), licensed under **GPL-3.0**. SPANDIX is not affiliated with or endorsed by Apple.

---

## Features

Based on the verified implementation in this repository:

- **Dynamic Notch & Floating Island Mode:** Adapts seamlessly to physical MacBook notches and renders a floating pill on non-notched / external displays, with multi-display support, Space persistence, fullscreen auto-hide policies, and custom idle Lottie animations.
- **Media Player & Live Waveform:** Supports Apple Music, Spotify (with optional Canvas & Like Song OAuth PKCE), YouTube Music desktop API, TIDAL, Amazon Music, Cider, NetEase/QQ Music, and macOS Now Playing (`MediaRemoteAdapter`), plus real-time Metal/CoreAudio waveform visualization, AirPlay device selection, and synced/unsynced lyrics (`lrclib.net`, NetEase, local Apple Music tags).
- **Live Activities & Timers:** Built-in timer with presets & recurring alerts, Apple Clock timer mirroring, Reminders live activities, browser download progress, Focus / Do Not Disturb indicator, Screen Recording indicator with stop control, camera/microphone privacy indicators, network connectivity HUD, and battery status HUDs.
- **System HUD Replacement:** Replaces native volume, brightness, keyboard backlight, Caps Lock, and Bluetooth device HUDs, with optional BetterDisplay and Lunar DDC integration and per-app volume control (`AppVolumeTap`).
- **Productivity Workspace:** Drag-and-drop File Shelf with format conversion and AirDrop / LocalSend peer transfer, built-in Clipboard Manager (or external Maccy integration), Color Picker, two-way Apple Notes sync, embedded Terminal (`SwiftTerm`), Screen Assistant (AI chat with Gemini, OpenAI, Claude, Groq, or local Ollama), LLM usage/quota tracker, Caffeinate keep-awake, and screen/keyboard cleaning mode.
- **Lock Screen Widgets:** Lock screen media panel, album art / live canvas wallpaper mode, timer widget, weather widget (`Open-Meteo` / `wttr.in`), and reminder widget.
- **Extensions API:** Supports third-party Live Activities, Lock Screen Widgets, Notch Experiences, and Shelf sharing over XPC (`com.balavardhanthota.spandix.xpc`) and local WebSocket JSON-RPC (`localhost:9020`).

---

## Screenshots

> **Note:** Screenshots for SPANDIX will be added here after compiling and capturing the updated UI in Xcode 16+.

| Surface | Status |
|---|---|
| Expanded Notch & Media Workspace | *Screenshot placeholder — capture pending Xcode build* |
| Live Activities & Timers | *Screenshot placeholder — capture pending Xcode build* |
| Settings & Onboarding | *Screenshot placeholder — capture pending Xcode build* |

---

## System Requirements

- **macOS:** macOS 14.6 (Sonoma) or later (macOS 15+ recommended for full test suite & lock-screen features).
- **Hardware:** Apple Silicon (arm64) Macs and Intel Macs supported by the target SDK; designed for MacBooks with a notch and compatible with external / non-notched displays.
- **Build Tools:** Xcode 16 or later (Swift 6.1+ toolchain) for full `.app` compilation.

---

## Installation

> Public prebuilt releases will be published on [GitHub Releases](https://github.com/balavardhanthota/SPANDIX/releases) once Developer ID signing, Apple notarization, and Sparkle EdDSA keys are configured (see [docs/RELEASE_GUIDE.md](docs/RELEASE_GUIDE.md)).

When installing a signed release DMG:

1. Download `SPANDIX-<version>.dmg` and verify its `.sha256` checksum.
2. Drag **SPANDIX.app** to `/Applications`.
3. Launch SPANDIX and complete the guided onboarding to grant any optional macOS permissions you choose to enable.

---

## Permissions

SPANDIX only requests permissions for the features you opt into:

| Permission | Purpose | Required? |
|---|---|---|
| **Accessibility** | Intercept media/volume/brightness keys for custom HUDs, TIDAL menu controls, and focus/dock integration. | Optional (for HUD replacement) |
| **Calendar & Reminders** | Display upcoming calendar events and reminder live activities in the notch and lock screen. | Optional |
| **Camera** | Live preview for the notch Mirror feature (no video is recorded or saved). | Optional |
| **Microphone / Audio Capture** | Real-time music waveform visualization, per-app volume routing, and voice input for Screen Assistant. | Optional |
| **Screen Recording** | Capturing screenshots for the Screen Assistant AI feature. | Optional |
| **Automation (Apple Events)** | Controlling Apple Music, Spotify, and syncing with Apple Notes. | Optional |
| **Location** | Local weather on the Lock Screen widget (a manual custom city can be set instead). | Optional |
| **Bluetooth** | Detecting connected Bluetooth audio devices and battery levels. | Optional |
| **Desktop / Documents / Downloads** | Reading/saving Shelf files, downloads indicator, and screenshots. | Optional |

---

## Building from Source

```sh
git clone https://github.com/balavardhanthota/SPANDIX.git
cd SPANDIX
open DynamicIsland.xcodeproj
```

1. Select the **`DynamicIsland`** scheme in Xcode (product output: **`SPANDIX.app`**).
2. Configure your signing team under **Signing & Capabilities** (or build locally for development).
3. Press **Cmd + R** to build and run.

### Command-line build (CI / local with Xcode installed)

```sh
xcodebuild build \
  -project DynamicIsland.xcodeproj \
  -scheme DynamicIsland \
  -destination "platform=macOS" \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=NO
```

### Running standalone regression tests (works with Command Line Tools)

```sh
TMPDIR=/tmp CLANG_MODULE_CACHE_PATH=/tmp/mc SWIFT_MODULECACHE_PATH=/tmp/mc \
  python3 -m unittest discover -s tests -p "test_*.py" -v
bash tests/run_timer_alert_regression.sh
```

---

## Development Setup & Architecture

- Active development takes place directly on the **`main`** branch.
- See [docs/PROJECT_AUDIT.md](docs/PROJECT_AUDIT.md) for a detailed breakdown of the Xcode targets, SwiftUI architecture, managers, dependencies, and background services.
- See [docs/ROADMAP.md](docs/ROADMAP.md) for the evaluated SPANDIX feature roadmap.

---

## Extensions

SPANDIX hosts:
- **Mach XPC Service:** `com.balavardhanthota.spandix.xpc`
- **Local WebSocket JSON-RPC 2.0 Server:** `127.0.0.1:9020` / `[::1]:9020` (loopback only)

Protocol compatibility with `AtollExtensionKit` descriptors and JSON-RPC methods is preserved. See [docs/extension-content-layout.md](docs/extension-content-layout.md) for layout details.

---

## Known Limitations

- **Developer ID Signing & Auto-Updates:** Prebuilt notarized DMGs and Sparkle EdDSA auto-updates require the maintainer's Apple Developer ID signing credentials and EdDSA keys (`SUPublicEDKey` is currently left unconfigured in `DynamicIsland/Info.plist` until release signing is provisioned; see [docs/RELEASE_GUIDE.md](docs/RELEASE_GUIDE.md)).
- **Accessibility Permission on Local Rebuilds:** Rebuilding locally with ad-hoc signing changes the app's code signature, so macOS may require removing and re-adding **SPANDIX** under *System Settings → Privacy & Security → Accessibility*.
- **Full Xcode Required:** Building the full `SPANDIX.app` bundle and running `DynamicIslandTests` requires Xcode (`xcodebuild`) and macOS 14.6+; Command Line Tools alone can only execute the standalone Python and `swiftc` regression checks.

---

## Troubleshooting & FAQ

- **Accessibility shows enabled in System Settings but HUDs don't appear:** After rebuilding or re-signing the app, macOS TCC can retain a stale code-signature entry. Remove **SPANDIX** from *System Settings → Privacy & Security → Accessibility* using the `−` button and add it back.
- **Native macOS volume/brightness HUD still appears:** Ensure Accessibility permission is granted and System HUD replacement is enabled in *SPANDIX Settings → Controls*.
- **Full-text Xcode build fails with `xcodebuild requires Xcode`:** Install full **Xcode 16+** from the Mac App Store / Apple Developer and run `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`.

---

## Security & Privacy

See [SECURITY.md](SECURITY.md) for vulnerability reporting and [docs/SECURITY.md](docs/SECURITY.md) for an accurate inventory of local storage, Keychain items, permissions, and outbound network requests.

---

## Contributing

Contributions are welcome via pull requests to `main`. Please read [CONTRIBUTING.md](CONTRIBUTING.md) and [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) before opening a pull request.

---

## Credits & Licensing

SPANDIX is licensed under the **GNU General Public License v3.0** ([LICENSE](LICENSE)). See [NOTICE](NOTICE), [TRADEMARKS](TRADEMARKS), [COPYRIGHT_ASSETS](COPYRIGHT_ASSETS), [THIRD_PARTY_LICENSES](THIRD_PARTY_LICENSES), and [docs/LICENSING.md](docs/LICENSING.md) for full attribution and compliance details.

SPANDIX is an independent derivative based on:
- **[Atoll](https://github.com/Ebullioscopic/Atoll)** (GPL-3.0) by Ebullioscopic / Atoll Contributors
- **[boring.notch](https://github.com/TheBoredTeam/boring.notch)** (GPL-3.0) by TheBoredTeam

Upstream open-source libraries and integrations acknowledged include `MediaRemoteAdapter` (Jonas van den Berg, BSD 3-Clause), `Sparkle`, `SwiftTerm`, `SkyLightWindow`, `Defaults`, `KeyboardShortcuts`, `LaunchAtLogin-Modern`, `LottieUI`, `Pow`, `swiftui-introspect`, `swift-collections`, `MacroVisionKit`, `AtollExtensionKit`, `Open-Meteo`, `lrclib.net`, and Eddy Gann (`FingerprintScan.json`, Lottie Simple License).
