# SPANDIX Product Roadmap & Technical Evaluation

This roadmap outlines potential SPANDIX-exclusive capabilities **after** the baseline build, test suite, and release pipeline are validated in Xcode. Each candidate is evaluated strictly against real macOS APIs, privacy constraints, performance impact, UX value, and maintenance cost.

---

## Phase A — Personalization

### 1. Custom Notch Themes & Accent Profiles
- **Feasibility:** High. Built on existing `NotchShape`, `DynamicIslandViewModel`, and `SpandixBrand` color tokens.
- **macOS APIs:** SwiftUI `ShapeStyle`, `Material`, macOS appearance notifications (`NSApp.effectiveAppearance`), SwiftUI `Color`.
- **Privacy & Performance:** Zero extra permissions; negligible memory overhead if using solid/gradient vector styles instead of offscreen blur passes (keep 120 Hz ProMotion performance intact by keeping shadows on the silhouette only).
- **Maintenance Cost:** Low.

### 2. Per-Surface Motion & Animation Profiles
- **Feasibility:** High. Builds on `notchAnimationSpeed` and `accessibilityReduceMotion`.
- **macOS APIs:** SwiftUI `Animation.spring`, `NSWorkspace.accessibilityDisplayShouldReduceMotion`.
- **UX & Performance:** Presets (*Crisp*, *Fluid*, *Reduced*) give users predictable physics without exposing brittle raw spring constants.
- **Maintenance Cost:** Low.

---

## Phase B — Productivity

### 1. Quick Capture Scratchpad & Pin-to-Notch Notes
- **Feasibility:** High. Extends existing `NotchNotesView` and `AppleNotesSyncManager`.
- **macOS APIs:** SwiftUI `TextEditor`, `KeyboardShortcuts`, optional Apple Events (`Notes.app` sync).
- **Privacy & Performance:** Stored locally in `UserDefaults`/App Support; no network required unless Apple Notes iCloud sync is enabled by the user via macOS Notes.
- **Maintenance Cost:** Low–Medium.

### 2. Quick Actions Command Palette (Notch Launcher)
- **Feasibility:** High. Triggered by a global shortcut or notch tab action (toggle Keep Awake, clean screen, start preset timer, color picker, clear clipboard).
- **macOS APIs:** `KeyboardShortcuts`, `NSWorkspace` (open URLs/apps), internal managers (`TimerManager`, `CaffeinateManager`, `ScreenCleaningManager`).
- **Privacy & Performance:** 100% local, zero new permissions.
- **Maintenance Cost:** Low.

### 3. Calendar & Clipboard Refinements
- **Feasibility:** High. Add one-click meeting link extraction (`Zoom`/`Meet`/`Teams` URLs from `EKEvent.notes`/`url`) and regex/type filters (links, code, colors, images) in `NotchClipboardView` / `ClipboardPanel`.
- **macOS APIs:** `EventKit` (already integrated), `NSPasteboard`.
- **Privacy:** Local-only inspection of already-authorized calendar events and clipboard items.
- **Maintenance Cost:** Low–Medium.

---

## Phase C — Intelligent Workspace

### 1. Context-Aware Notch Surfacing (Local Rule Engine)
- **Feasibility:** Medium–High. Surface relevant actions locally based on active app bundle ID or system state (e.g., show Timer/Meeting join chip 5 minutes before a Calendar event; prioritize Terminal/Stats when an IDE is frontmost; prioritize Media controls when music starts).
- **macOS APIs:** `NSWorkspace.didActivateApplicationNotification`, `EventKit`, `MusicManager`.
- **Privacy & Performance:** Fully on-device, event-driven (no continuous polling, no Accessibility window-content scraping unless explicitly opted in).
- **Maintenance Cost:** Medium.

### 2. Smart Notification & Live Activity Prioritization
- **Feasibility:** Medium. Cooldowns, priority rules, and Do-Not-Disturb-aware suppression across Timer, Downloads, Reminders, Battery, and Extension activities.
- **Note on macOS constraints:** macOS does **not** expose a public API to intercept arbitrary Notification Center banners from other apps without Full Disk Access to the system Notification DB (which upstream intentionally avoided/restricted). SPANDIX will **not** promise universal third-party Notification Center interception without supported APIs; focus remains on system events, first-party integrations, and explicit Extension APIs.
- **Maintenance Cost:** Medium.

### 3. Workflow Automation Hooks (Apple Shortcuts / URL Schemes)
- **Feasibility:** High. Expose a `spandix://` URL scheme and `AppIntents` actions (start timer, toggle Keep Awake, add shelf item, show live activity) so users can trigger SPANDIX from macOS Shortcuts and Raycast/Alfred.
- **macOS APIs:** `AppIntents` (macOS 13+), `NSAppleEventManager` URL handling.
- **Privacy & Performance:** On-demand execution, zero background overhead.
- **Maintenance Cost:** Low–Medium.

---

## Phase D — Ecosystem & Security Hardening

### 1. Explicit Extension Consent & Scoped Permissions
- **Feasibility:** High (Priority Security Improvement). Currently `ExtensionXPCService` and `ExtensionRPCService` auto-authorize local clients on first request. Adding a one-time user confirmation prompt (similar to TCC) with per-scope grants (`liveActivities`, `lockScreenWidgets`, `notchExperiences`, `fileSharing`) and optional shared-secret handshake for WebSocket RPC significantly improves local security.
- **Maintenance Cost:** Low–Medium.

### 2. SPANDIX Extension SDK (`SpandixExtensionKit` / JSON-RPC)
- **Feasibility:** Medium–High. Fork/publish an independent Swift package alongside `spandix.*` JSON-RPC method aliases while keeping `AtollExtensionKit` descriptor compatibility for existing extensions.
- **Maintenance Cost:** Medium (requires maintaining a separate Swift package repo).

### 3. Custom User Widgets (Declarative JSON/SwiftUI Cards)
- **Feasibility:** Medium. Allow users or local scripts to push structured cards (metrics, build status, CI status, weather) into the notch via `ExtensionRPCServer` or `AppIntents` without needing a separate compiled `.app`.
- **Security constraint:** Must avoid arbitrary unsandboxed code execution (`JavaScriptCore` / `WKWebView` scripts should remain strictly capability-restricted).
- **Maintenance Cost:** Medium–High.
