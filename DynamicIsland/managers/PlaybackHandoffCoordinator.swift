/*
 * SPANDIX
 * Copyright (C) 2024-2026 Atoll Contributors / SPANDIX
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <https://www.gnu.org/licenses/>.
 */

import AppKit
import ApplicationServices
import Foundation

/// Pure state tracker that decides when a newly active music app should
/// automatically pause the previously playing music app.
struct PlaybackHandoffTracker {
    private(set) var activeBundleIdentifier: String?
    private var lastPauseDateByBundle: [String: Date] = [:]
    private let cooldown: TimeInterval

    init(cooldown: TimeInterval = 2.5) {
        self.cooldown = cooldown
    }

    /// Evaluates a playback state update and returns the previous bundle identifier
    /// that should be paused, if playback switched to a different active app.
    mutating func evaluate(
        bundleIdentifier: String,
        isPlaying: Bool,
        autoPauseEnabled: Bool,
        now: Date = Date()
    ) -> String? {
        let normalizedBundle = bundleIdentifier
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedBundle.isEmpty else { return nil }

        guard isPlaying else {
            // If the currently tracked player paused itself, clear it only when
            // re-enabled or superseded; keeping `activeBundleIdentifier` until
            // another player starts prevents stale re-pausing.
            if activeBundleIdentifier?.caseInsensitiveCompare(normalizedBundle) == .orderedSame {
                activeBundleIdentifier = nil
            }
            return nil
        }

        let previous = activeBundleIdentifier
        activeBundleIdentifier = normalizedBundle

        guard autoPauseEnabled,
              let previous,
              previous.caseInsensitiveCompare(normalizedBundle) != .orderedSame else {
            return nil
        }

        let key = previous.lowercased()
        if let lastPaused = lastPauseDateByBundle[key],
           now.timeIntervalSince(lastPaused) < cooldown {
            return nil
        }

        lastPauseDateByBundle[key] = now
        return previous
    }

    mutating func reset() {
        activeBundleIdentifier = nil
        lastPauseDateByBundle.removeAll()
    }
}

/// Sends a targeted, best-effort pause signal to a previously active media app
/// without disturbing the newly active player.
@MainActor
final class PlaybackHandoffCoordinator {
    static let shared = PlaybackHandoffCoordinator()

    private var tracker = PlaybackHandoffTracker()

    private init() {}

    func handlePlaybackUpdate(
        bundleIdentifier: String,
        isPlaying: Bool,
        autoPauseEnabled: Bool
    ) {
        guard let previousBundle = tracker.evaluate(
            bundleIdentifier: bundleIdentifier,
            isPlaying: isPlaying,
            autoPauseEnabled: autoPauseEnabled
        ) else {
            return
        }

        Self.pausePlayer(bundleIdentifier: previousBundle)
    }

    func reset() {
        tracker.reset()
    }

    static func pausePlayer(bundleIdentifier: String) {
        let lower = bundleIdentifier.lowercased()
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).isEmpty else {
            return
        }

        Task.detached(priority: .utility) {
            // 1. Direct AppleScript pause for natively scriptable macOS players
            if lower == "com.apple.music" {
                _ = runAppleScript("tell application id \"com.apple.Music\" to if player state is playing then pause")
                return
            }
            if lower == "com.spotify.client" {
                _ = runAppleScript("tell application id \"com.spotify.client\" to if player state is playing then pause")
                return
            }

            // 2. Targeted AX Pause menu item in the previous player's menu bar
            // (works for YouTube Music Desktop, TIDAL, Cider, VLC, IINA, Chrome PWAs, etc.
            // without bringing the previous app forward or affecting the new player).
            if await triggerPauseMenuItemViaAccessibility(bundleIdentifier: bundleIdentifier) {
                return
            }
        }
    }

    nonisolated private static func runAppleScript(_ source: String) -> Bool {
        guard let script = NSAppleScript(source: source) else { return false }
        var error: NSDictionary?
        script.executeAndReturnError(&error)
        return error == nil
    }

    @MainActor
    private static func triggerPauseMenuItemViaAccessibility(bundleIdentifier: String) -> Bool {
        guard AXIsProcessTrusted() else { return false }
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).first else {
            return false
        }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, 0.35)

        var menuBarValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXMenuBarAttribute as CFString, &menuBarValue) == .success,
              let menuBar = menuBarValue else {
            return false
        }

        return findAndPressPauseMenuItem(in: menuBar as! AXUIElement, depth: 0)
    }

    private static func findAndPressPauseMenuItem(in element: AXUIElement, depth: Int) -> Bool {
        guard depth <= 3 else { return false }

        var titleValue: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXTitleAttribute as CFString, &titleValue) == .success,
           let title = titleValue as? String {
            let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if trimmed == "pause" || trimmed == "pause playback" || trimmed == "play/pause" {
                var enabledValue: CFTypeRef?
                let isEnabled = (AXUIElementCopyAttributeValue(element, kAXEnabledAttribute as CFString, &enabledValue) == .success)
                    ? ((enabledValue as? Bool) ?? true)
                    : true
                if isEnabled, AXUIElementPerformAction(element, kAXPressAction as CFString) == .success {
                    return true
                }
            }
        }

        var childrenValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &childrenValue) == .success,
              let children = childrenValue as? [AXUIElement] else {
            return false
        }

        for child in children {
            if findAndPressPauseMenuItem(in: child, depth: depth + 1) {
                return true
            }
        }
        return false
    }
}
