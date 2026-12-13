<p align="center">
  <img src=".github/assets/spandix-logo.png" alt="SPANDIX logo" width="112">
</p>

<h1 align="center">SPANDIX</h1>

<p align="center"><strong>Your Mac. More Alive.</strong></p>

<p align="center">
  Native macOS productivity, Dynamic Island pill &amp; intelligent notch utility built in Swift and SwiftUI.
</p>

<p align="center">
  <a href="https://github.com/balavardhanthota/SPANDIX/releases"><img src="https://img.shields.io/github/v/release/balavardhanthota/SPANDIX?style=flat-square&label=Download%20Release&color=3b82f6" alt="Download Latest Release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-1f2937?style=flat-square" alt="GPL-3.0 License"></a>
  <a href="https://github.com/balavardhanthota/SPANDIX/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/balavardhanthota/SPANDIX/ci.yml?branch=main&style=flat-square&label=CI" alt="CI Status"></a>
</p>

---

## Download & Install

> [!NOTE]
> Users can download **SPANDIX** directly from **[GitHub Releases](https://github.com/balavardhanthota/SPANDIX/releases)** — no external website is required. *(Until the first tagged DMG release is published on GitHub Releases, follow [Building from Source](#building-from-source) below to run SPANDIX directly from Xcode.)*

1. Go to **[GitHub Releases](https://github.com/balavardhanthota/SPANDIX/releases)** and download the latest **`SPANDIX-<version>.dmg`** (and verify its `.sha256` checksum if provided).
2. Open the DMG and drag **`SPANDIX.app`** into **`/Applications`**.
3. Launch **SPANDIX** from `/Applications` and follow onboarding for the optional macOS permissions you want to enable.
4. **If installing an unnotarized / local test build:** macOS Gatekeeper may ask for confirmation on first open — right-click **`SPANDIX.app` → Open**, or allow it under *System Settings → Privacy & Security*. Production public DMGs require Developer ID signing and Apple notarization (see [docs/RELEASE_GUIDE.md](docs/RELEASE_GUIDE.md)).

---

## Overview

**SPANDIX** transforms the MacBook notch—and external or non-notched displays—into an intelligent, responsive workspace for incoming calls, media playback, edge lighting, timers, system HUDs, and quick utilities.

SPANDIX is an independent derivative project built on [Atoll](https://github.com/Ebullioscopic/Atoll) and [boring.notch](https://github.com/TheBoredTeam/boring.notch), licensed under **GPL-3.0**. SPANDIX is not affiliated with or endorsed by Apple.

---

## Screenshots

| Feature | Preview |
|---|---|
| **Local Call Live Activity + Edge Lights** (Caller name, mobile number, Lift & Hang Up buttons, hover-locked during calls, plus real live talk timer after lifting) | ![SPANDIX Call Live Activity](docs/images/call-live-activity.png) |
| **Expanded Notch / Pill Workspace** (Edge Lights, larger album artwork, track progress, Audio Visualizer, Clipboard & Battery pill) | ![SPANDIX Expanded Notch](docs/images/expanded-notch-edge-lights.png) |
| **Closed Notch / Pill Live Activity** (Album thumbnail, glowing Edge Lights rim, and live spectrogram bars) | ![SPANDIX Closed Notch](docs/images/closed-notch-edge-lights.png) |
| **Battery & Power Status HUD** | ![SPANDIX Power HUD](docs/images/charging-power-preview.png) |

---

## Features

Based on the verified implementation in this repository:

- **Dynamic Notch & Two Pill Styles:**
  - Switch between **Standard Notch** and **Dynamic Island Pill** (including on built-in notched MacBooks), with **iPhone Pill** (continuous rounded corners) or **Classic Dynamic Island** curvature.
  - **4-Axis Live Size Controls** (*Settings → Appearance → Notch & Pill size*): interactively adjust **Closed Length** (left ↔ right), **Closed Width** (top ↕ bottom), **Opened Length** (left ↔ right), and **Opened Width** (top ↕ bottom) in both Standard and Minimalistic modes.
- **Luminous Edge Lights:**
  - Perimeter rim lighting in **SPANDIX Glow** (Electric Blue / Indigo), **System Accent**, **Music Album Tint**, or **Spectrum** styles, with adjustable intensity and optional active-only visibility.
- **Local-Only Call Live Activity (*Settings → Calls*):**
  - Displays incoming/active caller **name**, **mobile number**, **Lift (Accept)** and **Hang Up (Decline/End)** buttons, plus a real-time **talk timer (`MM:SS`)** once lifted.
  - Locks hover/tap opening on the closed notch while a call is active so moving your mouse to answer or hang up never opens the internal music screen accidentally.
  - **100% local in volatile RAM:** Reads local `NotificationCenter`, `FaceTime`, `Phone`, `InCallService`, and menu bar call status strictly via macOS Accessibility — zero network traffic and zero disk call logs.
- **Media Player, Larger Artwork & Lyrics:**
  - Supports Apple Music, Spotify (with optional Canvas & Like Song OAuth PKCE), YouTube Music desktop API, TIDAL, Amazon Music, Cider, NetEase/QQ Music, and macOS Now Playing (`MediaRemoteAdapter`), plus real-time Metal/CoreAudio waveform visualization, AirPlay device selection, browser/YouTube title cleanup, and synced/untimed lyrics (`lrclib.net`, NetEase, local Apple Music tags).
- **In-Pill Clipboard Manager (*Settings → Clipboard*):**
  - Copy/paste history (`Inside Notch / Pill` by default, plus Panel/Popover/Split modes) with a 1-tap header icon inside both Standard and Minimalistic pills, drag-and-drop cards, and optional history persistence.
- **Live Activities, Clock Timers & Reminders:**
  - Built-in timer with presets, **Mirror macOS Clock timers** (*Settings → Timer*), **Reminders & Calendar** live activities (*Settings → Calendar*), browser download progress, Focus / Do Not Disturb indicator, Screen Recording indicator with stop control, camera/microphone privacy indicators, network connectivity HUD, and battery status HUDs.
- **Volume & System HUD Toggles (*Settings → Controls*):**
  - Replace native volume, brightness, keyboard backlight, Caps Lock, and Bluetooth device HUDs with clean ON/OFF toggles (including BetterDisplay & Lunar DDC) and per-app volume control (`AppVolumeTap`).
- **Productivity Workspace & Lock Screen Widgets:**
  - Drag-and-drop File Shelf with format conversion and AirDrop / LocalSend peer transfer, Color Picker, two-way Apple Notes sync, embedded Terminal (`SwiftTerm`), Screen Assistant (AI chat with Gemini, OpenAI, Claude, Groq, or local Ollama), LLM usage/quota tracker, Caffeinate keep-awake, Lock Screen media/timer/weather/reminder widgets, and XPC (`com.balavardhanthota.spandix.xpc`) + local WebSocket (`localhost:9020`) Extensions API.

---

## System Requirements

- **macOS:** macOS 14.6 (Sonoma) or later (macOS 15+ recommended for full test suite & lock-screen features).
- **Hardware:** Apple Silicon (arm64) Macs and Intel Macs supported by the target SDK; designed for MacBooks with a notch and external / non-notched displays.
- **Build Tools (for building from source):** Xcode 16 or later (Swift 6.1+ toolchain).

---

## Permissions

SPANDIX only requests permissions for the features you opt into:

| Permission | Purpose | Required? |
|---|---|---|
| **Accessibility** | Local Call Live Activity (`NotificationCenter` / `FaceTime` Lift & Hang Up), Clock timer mirroring, media/volume/brightness HUD interception, and TIDAL controls. All call data stays 100% local in memory. | Optional (required for Calls, HUDs & Clock mirror) |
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
2. Press **Cmd + R** (`⌘R`) to build and run.

### Command-line build (CI / local with Xcode installed)

```sh
xcodebuild build \
  -project DynamicIsland.xcodeproj \
  -scheme DynamicIsland \
  -configuration Release \
  -destination "platform=macOS" \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=NO
```

### Running standalone & Xcode tests

```sh
# Standalone Python & Swift regression checks
TMPDIR=/tmp CLANG_MODULE_CACHE_PATH=/tmp/mc SWIFT_MODULECACHE_PATH=/tmp/mc \
  python3 -m unittest discover -s tests -p "test_*.py" -v
bash tests/run_timer_alert_regression.sh

# Full Xcode unit test suite
xcodebuild test \
  -project DynamicIsland.xcodeproj \
  -scheme DynamicIsland \
  -destination "platform=macOS" \
  -only-testing:DynamicIslandTests \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=NO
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

- **Developer ID Signing & Auto-Updates:** Prebuilt notarized DMGs and Sparkle EdDSA auto-updates require the maintainer's Apple Developer ID signing credentials and EdDSA keys (`SUPublicEDKey` is currently unconfigured in `DynamicIsland/Info.plist` until release signing is provisioned; see [docs/RELEASE_GUIDE.md](docs/RELEASE_GUIDE.md)).
- **Accessibility Permission on Local Rebuilds:** Rebuilding locally with ad-hoc signing changes the app's code signature, so macOS may require removing and re-adding **SPANDIX** under *System Settings → Privacy & Security → Accessibility*.
- **Full Xcode Required:** Building `SPANDIX.app` and running `DynamicIslandTests` requires Xcode (`xcodebuild`) and macOS 14.6+; Command Line Tools alone run only the standalone Python and `swiftc` regression checks.

---

## Troubleshooting & FAQ

- **Accessibility shows enabled in System Settings but Calls, Clock Timers, or HUDs don't work:** After rebuilding or updating the app, macOS TCC can retain a stale code-signature entry. Remove **SPANDIX** from *System Settings → Privacy & Security → Accessibility* using the `−` button and add it back (or click **Grant Call Access** under *Settings → Calls*).
- **Native macOS volume/brightness HUD still appears:** Ensure Accessibility permission is granted and System HUD replacement is enabled in *SPANDIX Settings → Controls*.
- **Timer or Clipboard tab missing in Settings sidebar:** Both remain accessible in *Settings → Productivity* even when Minimalistic UI is enabled; for the full multi-tab expanded notch bar, turn off **Enable Minimalistic UI** in *Settings → General*.

---

## Security & Privacy

See [SECURITY.md](SECURITY.md) for vulnerability reporting and [docs/SECURITY.md](docs/SECURITY.md) for an accurate inventory of local storage, Keychain items, local-only Call Live Activity, permissions, and outbound network requests.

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
