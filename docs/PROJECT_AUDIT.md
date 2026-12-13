# SPANDIX — Pre-Transformation Project Audit (Atoll / DynamicIsland Baseline)

**Audit Date:** 2026-12-13  
**Base Repository:** `https://github.com/Ebullioscopic/Atoll` (forked/cloned to `https://github.com/balavardhanthota/SPANDIX`)  
**Branch Audited:** `dev` (`origin/dev`, clean working tree at audit start)  
**Baseline Version:** `3.1.0` (build `1637`, `VERSION` file = `3.1.0`)

---

## 1. Repository & Project Structure

| Path | Role |
|---|---|
| `DynamicIsland.xcodeproj/` | Single Xcode project (`LastUpgradeVersion = 2600` in scheme), using `PBXFileSystemSynchronizedRootGroup` for `DynamicIsland/` and `Contents/`. |
| `DynamicIsland/` | Main macOS application source tree (403 Swift files, 1 Metal shader `metal/visualizer.metal`, `Assets.xcassets`, `Localizable.xcstrings`, `BluetoothHUDAnimations/*.mov`, `tr.lproj/InfoPlist.strings`, audio files `timer.mp3`, `unlock.mp3`). |
| `DynamicIslandTests/` | Unit test bundle (50+ `XCTest` suites using `@testable import Atoll`). |
| `DynamicIslandUITests/` | UI test bundle (`DynamicIslandUITests.swift`). |
| `tests/` | Standalone Python `unittest` + `swiftc` regression tests run in CI (`test_privacy_configuration.py`, `test_calendar_access.py`, `test_memory_footprint.py`, `test_timer_lifecycle.py`, `run_timer_alert_regression.sh`, etc.). |
| `Contents/Helpers/NowPlayingTestClient` | Bundled helper binary for MediaRemote adapter fallback. |
| `Frameworks/MediaRemoteAdapter.framework` & `mediaremote-adapter/` | Embedded `MediaRemoteAdapter.framework` and `mediaremote-adapter.pl` (BSD 3-Clause, Jonas van den Berg) for macOS Now Playing access. |
| `LottieAnimations/` | Bundled Lottie JSON animations (`Dog waiting.json`, `Moody Dog.json`, `Orange Cat Peeping.json`, `Reindeer.json`, `Lock.json`, `FingerprintScan.json`). |
| `Updates/` | Sparkle appcast XML feeds (`appcast.xml`, `appcast-beta.xml`, `appcast-alpha.xml`, `appcast-nightly.xml`). |
| `.github/workflows/` | GitHub Actions workflows (`ci.yml`, `release.yml`, `mirror-release.yml`, `nightly-merge.yml`, `update-pricing.yml`, `validate-changelog.yml`, `triage-slash-commands.yml`). |
| `scripts/` | Xcode project helper Ruby scripts and shell test scripts. |
| `docs/` | Technical docs (`charging-power.md`, `extension-content-layout.md`, `integrations/copilot-usage.md`, `releases/`). |

---

## 2. Xcode Targets, Build Configuration & Identifiers

### Targets
1. **`DynamicIsland`** (Main Application)
   - `PRODUCT_NAME`: `Atoll` (`Atoll.app`)
   - `INFOPLIST_KEY_CFBundleDisplayName`: `Atoll`
   - `PRODUCT_BUNDLE_IDENTIFIER`: `com.Ebullioscopic.Atoll.dev` (Debug), `com.Ebullioscopic.Atoll` (Release)
   - `MACOSX_DEPLOYMENT_TARGET`: `14.6`
   - `MARKETING_VERSION`: `3.1.0`, `CURRENT_PROJECT_VERSION`: `1637`
   - `SWIFT_VERSION`: `5.0` (compiled with Swift 6.1+ / Xcode 16+ toolchain per `ci.yml`)
   - `INFOPLIST_KEY_LSUIElement`: `YES` (menu-bar / accessory application)
   - `ASSETCATALOG_COMPILER_APPICON_NAME`: `AppIconDev` (Debug), `AppIcon` (Release), plus `AppIconAlpha`, `AppIconBeta`, `AppIconNightly` selected in CI via `release.yml`.
   - `CODE_SIGN_ENTITLEMENTS`: `DynamicIsland/DynamicIsland.entitlements`
   - `DEVELOPMENT_TEAM`: `9Y64TRM77N` (upstream team ID in `project.pbxproj` and `ExportOptions.plist`).

2. **`DynamicIslandTests`** (Unit Tests)
   - `PRODUCT_BUNDLE_IDENTIFIER`: `com.Ebullioscopic.Atoll.DynamicIslandTests`
   - `PRODUCT_MODULE_NAME`: `DynamicIslandTests`
   - `TEST_HOST`: `$(BUILT_PRODUCTS_DIR)/Atoll.app/Contents/MacOS/Atoll`
   - `MACOSX_DEPLOYMENT_TARGET`: `15.0`
   - Imports application module via `@testable import Atoll`.

3. **`DynamicIslandUITests`** (UI Tests)
   - `PRODUCT_BUNDLE_IDENTIFIER`: `com.atoll.DynamicIslandUITests`
   - `MACOSX_DEPLOYMENT_TARGET`: `14.0`
   - Queries accessibility identifier `"AtollNotch"`.

### Schemes
- `DynamicIsland.xcodeproj/xcshareddata/xcschemes/DynamicIsland.xcscheme` references `BuildableName = "Atoll.app"` (`BlueprintName = "DynamicIsland"`).

### Embedded Extensions / Helpers
- No `.appex` extension targets exist in `DynamicIsland.xcodeproj`.
- Extension integration is hosted *by* the main app via:
  - **Mach XPC listener**: `ExtensionXPCServiceHost` (`com.ebullioscopic.Atoll.xpc`, declared in `com.apple.security.mach-services` entitlement).
  - **Local WebSocket JSON-RPC 2.0 server**: `ExtensionRPCServer` on loopback `127.0.0.1:9020` and `[::1]:9020` using `Network.framework`.
  - **Distributed notifications**: `AtollDistributedNotifications` (`com.ebullioscopic.Atoll.lifecycle.didBecomeActive` / `didBecomeIdle`).
- Helper binary: `Contents/Helpers/NowPlayingTestClient`.

---

## 3. Frameworks & SPM Dependencies

From `DynamicIsland.xcodeproj/project.pbxproj`:
- `MacroVisionKit` (`https://github.com/TheBoredTeam/MacroVisionKit`)
- `LaunchAtLogin-Modern` (`https://github.com/sindresorhus/LaunchAtLogin-Modern`)
- `Sparkle` (`https://github.com/sparkle-project/Sparkle`)
- `open-meteo` (`https://github.com/open-meteo/open-meteo`)
- `AtollExtensionKit` (`https://github.com/Ebullioscopic/AtollExtensionKit`)
- `SkyLightWindow` (`https://github.com/Lakr233/SkyLightWindow`)
- `SwiftTerm` (`https://github.com/migueldeicaza/SwiftTerm`)
- `Pow` (`https://github.com/EmergeTools/Pow`)
- `swiftui-introspect` (`https://github.com/siteline/swiftui-introspect`)
- `KeyboardShortcuts` (`https://github.com/sindresorhus/KeyboardShortcuts`)
- `Defaults` (`https://github.com/sindresorhus/Defaults`)
- `LottieUI` (`https://github.com/jasudev/LottieUI.git`)
- `swift-collections` (`https://github.com/apple/swift-collections.git`)

System frameworks & private bridges used:
- SwiftUI, AppKit, Combine, AVFoundation, EventKit, CoreLocation, CryptoKit, Security, Network, OSLog, Metal, CoreBluetooth/IOKit (`IOReportBridging.swift`, `SMC.swift`), ApplicationServices (`AXIsProcessTrusted`), SkyLight/CGSSpace (`CGSSpace.swift`), and `AudioBridge.h` (CoreAudio Process Tap for real-time audio waveform & per-app volume).

---

## 4. Application Entry Point & SwiftUI Architecture

- **Entry point:** `DynamicIsland/DynamicIslandApp.swift` (`@main struct DynamicNotchApp: App` with `@NSApplicationDelegateAdaptor(AppDelegate.self)` and `MenuBarExtra`).
- **Windowing:**
  - `DynamicIslandWindow` (non-activating borderless `NSPanel` per screen or primary notch screen, placed in `CGSSpace` via `NotchSpaceManager`).
  - Dedicated `NSWindow` / `NSPanel` managers for Settings (`SettingsWindowController`), Onboarding (`showOnboardingWindow`), Clipboard panel, Color Picker panel, Screen Assistant panel, Terminal panel, Lock Screen widgets (music, timer, weather, reminder, live activity), and LocalSend device picker.
- **State & Coordination:**
  - `DynamicIslandViewCoordinator.shared` (`ObservableObject`) manages active notch tab, sneak-peek/expanding view state, display selection, and first-launch flags.
  - `DynamicIslandViewModel` (`ObservableObject`) manages per-screen notch open/closed state, sizing, camera preview, and hover state.
  - `Defaults` (`sindresorhus/Defaults`) persists user settings in `UserDefaults`.
  - Domain managers (`MusicManager`, `TimerManager`, `ClipboardManager`, `StatsManager`, `CalendarManager`, `LockScreenManager`, `LockScreenWeatherManager`, `ScreenRecordingManager`, `DoNotDisturbManager`, `PrivacyIndicatorManager`, `BluetoothAudioManager`, `NetworkConnectivityManager`, `DownloadManager`, `TerminalManager`, `ScreenAssistantManager`, `AppleNotesSyncManager`, `CaffeinateManager`, `LocalSendService`, etc.).

---

## 5. Entitlements, Permissions & Background Processes

### Entitlements (`DynamicIsland/DynamicIsland.entitlements`)
- `com.apple.security.cs.disable-library-validation`: `true` (required for `MediaRemoteAdapter` / dynamic plugin loading / Sparkle helpers)
- `com.apple.security.device.camera`: `true` (Mirror mode)
- `com.apple.security.mach-services`: `["com.ebullioscopic.Atoll.xpc"]`
- `com.apple.security.automation.apple-events`: `true`
- `com.apple.security.personal-information.calendars`: `true`
- `com.apple.security.temporary-exception.apple-events`: `com.spotify.client`, `com.apple.Music`, `com.apple.Notes`
- `com.apple.security.temporary-exception.mach-lookup.global-name`: `$(PRODUCT_BUNDLE_IDENTIFIER)-spks`, `$(PRODUCT_BUNDLE_IDENTIFIER)-spki` (Sparkle XPC services)
- **App Sandbox:** Not enabled (required by global event taps, Accessibility APIs, `OSDUIHelper` SIGSTOP/SIGCONT management, IOKit/SMC telemetry, `log stream` child processes, CoreAudio process taps, and KeychainReader).

### Info.plist (`DynamicIsland/Info.plist` + `INFOPLIST_KEY_*` in `project.pbxproj`)
- `NSAllowsArbitraryLoads = true` in `NSAppTransportSecurity` (allows local `http://localhost:*` connections for YouTube Music desktop client, Cider, Ollama local LLM, LocalSend LAN transfers, and user-configured URLs).
- Privacy usage strings for AppleMusic, AudioCapture, ScreenCapture, AppleEvents, Bluetooth, Calendars (including FullAccess), Camera, Desktop/Documents/Downloads folders, Location, Microphone, Reminders (including FullAccess).
- `SUFeedURL`, `SUPublicEDKey`, `SUEnableDownloaderService`, `SUEnableInstallerLauncherService` for Sparkle 2.

### Background Processes
- `MediaKeyInterceptor` / `SystemOSDManager` (intercepts media/volume/brightness keys and manages native `OSDUIHelper`).
- `/usr/bin/log stream` subprocesses (Bluetooth, system timer, Focus monitoring; terminated on app exit in `terminateLogStreamChildren()`).
- `AudioTap` / `AppVolumeTap` (CoreAudio taps when enabled).
- `ExtensionXPCServiceHost` + `ExtensionRPCServer` (loopback port 9020).
- `ClipboardManager` pasteboard polling (paused if external provider like Maccy is selected).
- `MemoryUsageMonitor`, `StatsManager`, `PrivacyIndicatorManager`, `NetworkConnectivityManager`.

---

## 6. Storage & Persistence

- **`UserDefaults` (`Defaults` library):** App preferences, UI layout, feature toggles, non-secret configuration (`SettingsPorter` exports/imports portable keys while denylisting secrets and device-specific identifiers).
- **macOS Keychain:**
  - `KeychainAIKeyStore` (`com.Ebullioscopic.Atoll.AIProviderKeys`) — Gemini, OpenAI, Claude, Groq, OpenAI-compatible keys.
  - `KeychainSpotifyTokenStore` (`com.Ebullioscopic.Atoll.SpotifyLibrary`) — Spotify OAuth tokens.
  - `CiderTokenStore` (`com.Ebullioscopic.Atoll.Cider`) — Cider app token.
  - `OpenRouter` key (`com.Ebullioscopic.Atoll.openrouter`).
  - `LocalSendClientIdentity` — self-signed P-256 certificate & key (`com.ebullioscopic.atoll.localsend.client-key`).
  - `ClaudeKeychainStore` — reads/refreshes Claude Code CLI credentials via `/usr/bin/security` (preserving ACLs).
- **Application Support / Caches:** Custom app icons (`~/Library/Application Support/DynamicIsland/AppIcons`), Extension files (`AtollExtensionFiles`), Lyrics disk cache, and lock screen wallpaper backups (`atoll_wallpaper_backup.plist`, `atoll_artwork_wallpaper_*`).

---

## 7. Update Mechanism & CI/CD

- **Updater:** Sparkle 2 (`SPUStandardUpdaterController`) with custom `AtollUpdaterDelegate` and custom SwiftUI `AtollUserDriver`.
- **Channels (`UpdateChannel`):** `stable`, `beta`, `alpha`, `nightly`, `dev`.
- **Feed URLs:** Currently hardcode `https://raw.githubusercontent.com/Ebullioscopic/Atoll/main/Updates/appcast*.xml` and `Info.plist` `SUPublicEDKey = q2YQaJ1umGkaIJWMGN9Isj5fx/YlUtxnzHEBqFtfZcg=`.
- **CI/CD (`.github/workflows/`):**
  - `ci.yml`: Runs 5 Python/Swift tests + `xcodebuild build` on `macos-15` and `macos-26` (ad-hoc signed, stripping `com.apple.security.mach-services` in CI).
  - `release.yml`: Archives, signs with `Developer ID Application: Hariharan Mudaliar (9Y64TRM77N)`, notarizes, creates DMG via `create-dmg`, generates Sparkle appcast, creates GitHub release, updates `Updates/appcast*.xml` on `main`.
  - `mirror-release.yml`: Mirrors repo and releases to `Atoll-Labs/Atoll` (must be disabled/removed or re-targeted for SPANDIX).
  - `update-pricing.yml`: Daily cron updating `DynamicIsland/managers/LLMUsage/pricing.json` from OpenRouter, gated on `Ebullioscopic/Atoll`.

---

## 8. Existing Product Features Identified

1. **Dynamic Notch & Dynamic Island Surface:** Physical notch integration + floating pill mode for non-notch / external displays, multi-display support, Space pinning (`CGSSpace`), fullscreen auto-hide policy, idle animations (Lottie).
2. **Media Player & Controls:** Apple Music, Spotify (including Canvas via `sp_dc` & Like Song via OAuth PKCE), YouTube Music (desktop API), TIDAL (Accessibility bridge), Amazon Music, Cider, NetEase/QQ Music, generic Now Playing (`MediaRemoteAdapter`), real-time Metal/CoreAudio waveform (`AudioTap` + `visualizer.metal`), synced/unsynced lyrics (`lrclib.net`, NetEase LRC/YRC, Apple Music local lyrics), AirPlay device picker.
3. **Live Activities & Timers:** Built-in timer with presets & alert controller, Apple Clock timer mirroring, Reminders live activities, browser download progress indicator, Do Not Disturb / Focus indicator, Screen Recording indicator & stop control, Privacy (camera/mic) indicator, Network connectivity HUD, Battery charging/low/full HUDs.
4. **System HUDs (OSD Replacement):** Volume, Display Brightness, Keyboard Backlight, Caps Lock, Bluetooth audio (AirPods 3D `.mov` animations & battery), BetterDisplay & Lunar DDC integration, Per-App Volume control (`AppVolumeTap`).
5. **Productivity Utilities:** File Shelf (drag & drop, file format conversion, AirDrop / LocalSend peer transfer), Clipboard Manager (history, pinned items, panel/popover/tab, external Maccy detection), Color Picker, Notes (two-way Apple Notes sync via AppleScript), Embedded Terminal (`SwiftTerm`), Screen Assistant (AI chat with screen capture, voice recording, Gemini/OpenAI/Claude/Groq/Ollama), LLM Usage & Quota Monitor (Claude, Codex, Copilot, DeepSeek, OpenRouter, Antigravity, NewAPI), Caffeinate (keep-awake), Screen/Keyboard Cleaning lock mode.
6. **Lock Screen Widgets & Replica:** Lock screen media panel, album art wallpaper / live canvas mode, timer widget, weather widget (`Open-Meteo` / `wttr.in`), reminder widget, extension lock screen widgets.
7. **Extensions Ecosystem:** `AtollExtensionKit` XPC (`com.ebullioscopic.Atoll.xpc`) and JSON-RPC WebSocket (`localhost:9020`) for third-party Live Activities, Lock Screen Widgets, Notch Experiences, and Shelf sharing.
8. **Settings, Onboarding & Diagnostics:** Multi-group searchable Settings window, Settings export/import (`SettingsPorter`), 6-step Onboarding wizard, log/crash report exporter.

---

## 9. Branding References & Third-Party Asset Licensing Summary

- **Atoll / Ebullioscopic references:** ~1,854 matches across `Localizable.xcstrings`, Swift sources, `project.pbxproj`, `Info.plist`, `DynamicIsland.entitlements`, `ExportOptions.plist`, `.github/`, `Updates/`, `ReadMe.md`, `CONTRIBUTING.md`, `SECURITY.md`, `NOTICE`, `TRADEMARKS`, `COPYRIGHT_ASSETS`, and `tests/`.
- **Third-Party Licenses & Assets:**
  - Core project & `boring.notch` base: **GPL-3.0**.
  - `MediaRemoteAdapter.framework` & `mediaremote-adapter.pl`: **BSD 3-Clause** (Jonas van den Berg, 2025).
  - `FingerprintScan.json`: **Lottie Simple License** (Eddy Gann).
  - Remaining Lottie animations (`Dog waiting.json`, `Moody Dog.json`, `Orange Cat Peeping.json`, `Reindeer.json`, `Lock.json`) and `BluetoothHUDAnimations/*.mov`: bundled in upstream repo (`COPYRIGHT_ASSETS` notes third-party assets retain their original licenses; exact upstream Lottie authors for non-FingerprintScan files should be documented as inherited from upstream Atoll/boring.notch).
  - Music service logos (`AmazonMusicLogo`, `CiderLogo`, `TidalLogo`, `YouTubeMusicLogo`), `LocalSend`, `Github`, `LinkedIn`, `chrome` icons: third-party brand marks used for identification.
  - SPM packages: MIT / Apache-2.0 / BSD / Sparkle licenses (to be cataloged in `THIRD_PARTY_LICENSES` and `docs/LICENSING.md`).

---

## 10. Identified Risks & Environment Constraints

1. **Build Tooling on Current Host:** `/Library/Developer/CommandLineTools` (Swift 6.4.2, `swiftc`, `codesign`, `notarytool`, `stapler`) is installed, **but full `Xcode.app` is not installed** on this machine (`xcodebuild` fails with `tool 'xcodebuild' requires Xcode`). Full `.app` compilation and `XCTest`/`XCUITest` execution require Xcode 16+ (or GitHub Actions `macos-15`/`macos-26` runners). Standalone `swiftc` regression tests and Python `unittest` suites can be executed locally.
2. **Breaking User Keychain/Settings/API Compatibility if Blindly Renamed:**
   - Renaming `AtollExtensionKit` protocol symbols (`AtollXPCServiceProtocol`, `AtollLiveActivityDescriptor`, etc.) would fail compilation because `AtollExtensionKit` is an external SPM package (`https://github.com/Ebullioscopic/AtollExtensionKit`). Keep `AtollExtensionKit` API/protocol symbol names intact while updating SPANDIX app-level identifiers carefully (and noting compatibility in docs).
   - `tests/test_privacy_configuration.py` asserts exact wording in `NSAppleEventsUsageDescription` and `release.yml` — must be updated alongside `project.pbxproj` and `release.yml`.
   - `NSAllowsArbitraryLoads = true` in `Info.plist` and `com.apple.security.cs.disable-library-validation = true` in entitlements are broad security relaxations inherited from upstream; must be accurately documented in `docs/SECURITY.md`.
   - `Sparkle` `SUPublicEDKey` in `Info.plist` belongs to upstream Atoll's private EdDSA key; SPANDIX must replace/remove upstream's key and document how the maintainer generates and configures their own EdDSA key pair before shipping updates.
   - `DEVELOPMENT_TEAM = 9Y64TRM77N` in `project.pbxproj` / `ExportOptions.plist` / `release.yml` belongs to upstream (`Hariharan Mudaliar`); must be cleared/parameterized so SPANDIX does not reference upstream's team ID or signing identity.
