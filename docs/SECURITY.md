# SPANDIX Security & Privacy Architecture

This document accurately describes how **SPANDIX** handles permissions, local data, credentials, network traffic, update verification, and system privileges based on the verified implementation in this repository.

---

## 1. Data Collection & Telemetry

- **No first-party analytics or crash-telemetry server:** SPANDIX contains no analytics SDK, telemetry collector, or remote crash-reporting upload pipeline.
- **No developer-controlled backend:** SPANDIX does not transmit user behavior, clipboard contents, screenshots, notes, or files to any SPANDIX-operated server.
- **Opt-in update checks:** When Sparkle automatic update checks are enabled, SPANDIX fetches the configured Sparkle appcast XML feed from `https://raw.githubusercontent.com/balavardhanthota/SPANDIX/main/Updates/` (`SPUUpdatePermissionResponse(..., sendSystemProfile: false)` in `AtollUserDriver.swift`).

---

## 2. Outbound Network Connections (Feature-Triggered)

SPANDIX makes outbound requests **only** for features you enable or invoke:

| Feature / Component | Endpoint(s) | Purpose & Data Sent |
|---|---|---|
| **Sparkle Updater** | `raw.githubusercontent.com/balavardhanthota/SPANDIX/.../Updates/appcast*.xml` & `github.com/balavardhanthota/SPANDIX/releases/...` | Checks for signed app updates and downloads DMG releases. |
| **Weather Widget** | `api.open-meteo.com`, `geocoding-api.open-meteo.com`, `air-quality-api.open-meteo.com`, `wttr.in` | Fetches forecast/AQI for your CoreLocation coordinates or user-entered custom city. |
| **Lyrics & Album Art** | `lrclib.net/api/search`, `itunes.apple.com/search`, NetEase lyrics APIs | Sends track title and artist to fetch lyrics/catalog metadata when enabled. |
| **Apple Music Animated Artwork** | `api.music.apple.com`, `mvod.itunes.apple.com` | Fetches animated album artwork streams when enabled. |
| **Spotify Canvas & Like Song** | `accounts.spotify.com`, `api.spotify.com`, `open.spotify.com`, `spclient.wg.spotify.com`, `raw.githubusercontent.com/xyloflake/spot-secrets-go/...` | PKCE OAuth (`spandix-spotify://oauth-callback`) for Liked Songs; optional user-provided `sp_dc` cookie for Canvas artwork. |
| **Screen Assistant (AI)** | `generativelanguage.googleapis.com`, `api.openai.com`, `api.anthropic.com`, `api.groq.com`, custom OpenAI-compatible URL, or local `http://localhost:11434` (Ollama) | Sends user prompts, optional attached files, or captured screenshots to the user-selected provider using the user's own API key. |
| **LLM Usage & Pricing** | `raw.githubusercontent.com/balavardhanthota/SPANDIX/.../pricing.json`, `api.deepseek.com`, `api.github.com` / `api.<tenant>.ghe.com`, `chatgpt.com/backend-api/wham/usage`, OpenRouter, NewAPI | Reads pricing table and queries usage/quota for explicitly configured provider accounts. |
| **Local Integrations** | `http://localhost:26538` (YouTube Music desktop), `http://localhost:<port>` (Cider), LAN HTTP/HTTPS (LocalSend) | Communicates locally or over LAN when enabled. |

---

## 3. Credential & Local Storage

### macOS Keychain (`Security.framework`)
Sensitive secrets are stored in the macOS Keychain rather than `UserDefaults`:
- **AI Provider API Keys:** `com.balavardhanthota.spandix.AIProviderKeys` (`KeychainAIKeyStore`).
- **Spotify Library OAuth Tokens:** `com.balavardhanthota.spandix.SpotifyLibrary` (`KeychainSpotifyTokenStore`).
- **Cider App Token:** `com.balavardhanthota.spandix.Cider` (`CiderTokenStore`).
- **DeepSeek / OpenRouter / NewAPI / Copilot Keys:** `com.balavardhanthota.spandix.deepseek`, `.openrouter`, `.new-api`, `.copilot-usage`.
- **LocalSend Mutual TLS Identity:** Self-signed ECDSA P-256 key & certificate (`com.balavardhanthota.spandix.localsend.client-key`, `LocalSendClientIdentity`).
- **Claude Code Quota:** Reads/updates existing `Claude Code-credentials-*` via `/usr/bin/security` stdin (`ClaudeKeychainStore`) to preserve Keychain partition ACLs without shell interpolation.
- **No hardcoded private API keys:** Verified no embedded OpenAI/Gemini/Anthropic/Groq/Sparkle private keys or signing certificates exist in the repository.

### `UserDefaults` & Application Support
- Preferences, feature toggles, non-secret configuration, Clipboard history (if persistence is enabled), Color Picker history, and local Notes live in `UserDefaults` (`com.balavardhanthota.spandix` / `.dev`) and `~/Library/Application Support/SPANDIX/` or `SPANDIXExtensions/`.
- `SettingsPorter` explicitly denylists API keys, tokens, cookies, credentials, clipboard history, and notes from exported JSON settings backups.

### Local Call Live Activity (`CallMonitorManager`)
- When enabled (`enableCallLiveActivity`) and Accessibility permission is granted (`AXIsProcessTrusted`), SPANDIX inspects local Notification Center / FaceTime UI elements strictly in volatile RAM to display incoming/active caller name, phone number, and Lift/Hang Up actions in the notch.
- Caller names, phone numbers, and call state are never logged, never saved to `UserDefaults` or disk, and never transmitted over any network; all references clear immediately from memory when the call ends.

---

## 4. Security Posture, Entitlements & Known Relaxations

SPANDIX is **not App Sandboxed** (`ENABLE_APP_SANDBOX = NO`) because core macOS utility features require global event taps (`MediaKeyInterceptor`), Accessibility APIs (`AXIsProcessTrusted`), CoreAudio process taps (`AudioTap`, `AppVolumeTap`), IOKit/SMC hardware telemetry, `OSDUIHelper` process control, and `/usr/bin/log stream` monitoring.

### Hardened Runtime & Entitlements (`DynamicIsland/DynamicIsland.entitlements`)
- `ENABLE_HARDENED_RUNTIME = YES`
- `com.apple.security.cs.disable-library-validation = true`: Required for loading `MediaRemoteAdapter.framework` and Sparkle framework helpers.
- `com.apple.security.device.camera = true`: Mirror preview.
- `com.apple.security.automation.apple-events = true` + temporary exceptions for `com.spotify.client`, `com.apple.Music`, `com.apple.Notes`.
- `com.apple.security.personal-information.calendars = true`.
- `com.apple.security.mach-services`: `com.balavardhanthota.spandix.xpc`.
- `com.apple.security.temporary-exception.mach-lookup.global-name`: `$(PRODUCT_BUNDLE_IDENTIFIER)-spks`, `$(PRODUCT_BUNDLE_IDENTIFIER)-spki` (Sparkle XPC).

### App Transport Security (`DynamicIsland/Info.plist`)
- `NSAllowsArbitraryLoads = true` is present in `Info.plist` because the app communicates with local plain-HTTP services (Cider, YouTube Music desktop client, Ollama `localhost:11434`, LocalSend LAN peers) and user-supplied custom URLs (custom idle Lottie URLs, custom OpenAI-compatible endpoints).
- `OpenAICompatibleEndpoint.chatCompletionsURL` enforces `https://` for all remote hosts and permits plain `http://` **only** for loopback (`localhost`, `127.0.0.1`, `::1`).
- `CopilotQuotaClient` rejects redirects and bounds JSON decoding to 1 MiB.

### Extension Interfaces (XPC & Local WebSocket RPC)
- **Local WebSocket (`ExtensionRPCServer`):** Bound exclusively to IPv4 and IPv6 loopback (`127.0.0.1:9020` and `[::1]:9020`), with peer verification (`isLoopback`) rejecting non-loopback peers (tested in `ExtensionRPCServerTests`).
- **Mach XPC (`ExtensionXPCServiceHost`):** Resolves client `bundleIdentifier` from `connection.processIdentifier` via `NSRunningApplication` and verifies it matches the provided `bundleIdentifier`.
- **Important security note:** Currently, `ExtensionXPCService` (on `.pending`) and `ExtensionRPCService` auto-authorize requesting local apps on first request (`Authorization` can then be revoked by the user in *Settings → Extensions*). Any local process running under the same user session can connect to `localhost:9020`. Hardening extension consent to require explicit user confirmation is tracked in [docs/ROADMAP.md](ROADMAP.md).

---

## 5. Update Security

- SPANDIX uses **Sparkle 2** with EdDSA signature verification (`SUPublicEDKey`).
- Upstream Atoll's `SUPublicEDKey` and feed URLs have been removed so SPANDIX cannot accept updates signed by or hosted on Atoll's infrastructure.
- Automatic update publishing is disabled until the repository maintainer configures their own Sparkle EdDSA key pair and Developer ID signing credentials (see [docs/RELEASE_GUIDE.md](RELEASE_GUIDE.md)).
