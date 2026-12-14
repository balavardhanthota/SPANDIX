/*
 * Atoll (DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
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

import Foundation
import Combine
import AppKit
import Defaults
#if canImport(ApplicationServices)
import ApplicationServices
#endif

/// Tracks accessibility permission status and exposes helpers to request access.
@MainActor
final class AccessibilityPermissionStore: ObservableObject {
    static let shared = AccessibilityPermissionStore()

    @Published private(set) var isAuthorized: Bool = AccessibilityPermissionStore.isAccessibilityAuthorized()

    private var pollingTask: Task<Void, Never>?
    private var observers: [NSObjectProtocol] = []

    private init() {
        // Trust can change at any time in System Settings; the bounded poll after a prompt
        // misses grants made later, leaving settings asking for a permission already given.
        // macOS posts this when the Accessibility list changes, slightly before AX reflects it.
        observers.append(DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.accessibility.api"),
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 300_000_000)
                AccessibilityPermissionStore.shared.refreshStatus()
            }
        })
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                AccessibilityPermissionStore.shared.refreshStatus()
            }
        })
    }

    deinit {
        pollingTask?.cancel()
    }

    /// Shows the system Accessibility prompt for a feature that starts on its own, at most once
    /// per build binary fingerprint. Including the executable timestamp + size ensures rebuilt
    /// local/ad-hoc app updates are detected when TCC invalidates a previous CDHash.
    nonisolated static func currentBuildPromptToken() -> String {
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
        guard let executableURL = Bundle.main.executableURL,
              let attrs = try? FileManager.default.attributesOfItem(atPath: executableURL.path) else {
            return build
        }
        let mtime = (attrs[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        let size = (attrs[.size] as? NSNumber)?.int64Value ?? 0
        return "\(build)-\(Int64(mtime))-\(size)"
    }

    nonisolated static func requestAutomaticPromptIfNeeded() {
#if canImport(ApplicationServices)
        guard !AppRuntimeEnvironment.isRunningTests else { return }
        let token = currentBuildPromptToken()
        guard Defaults[.didAutoPromptAccessibilityForBuild] != token else { return }

        // Delay startup check briefly so macOS TCC / LaunchServices finishes warming up
        // after a reboot before deciding whether Accessibility is genuinely missing.
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            guard !AXIsProcessTrusted() else { return }
            guard Defaults[.didAutoPromptAccessibilityForBuild] != token else { return }
            Defaults[.didAutoPromptAccessibilityForBuild] = token
            UserDefaults.standard.synchronize()
            let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            _ = AXIsProcessTrustedWithOptions([promptKey: true] as CFDictionary)
        }
#endif
    }

    func refreshStatus() {
        updateAuthorizationStatus(to: Self.isAccessibilityAuthorized())
    }

    func requestAuthorizationPrompt() {
#if canImport(ApplicationServices)
        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options: CFDictionary = [promptKey: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
#endif
        beginPollingForStatusChanges()
    }

    /// Resets any stale TCC Accessibility grant (common when overwriting an ad-hoc build)
    /// and immediately triggers a fresh system Accessibility prompt.
    func resetStaleGrantAndPrompt() {
        let bundleID = Bundle.main.bundleIdentifier ?? "com.balavardhanthota.spandix"
        Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
            process.arguments = ["reset", "Accessibility", bundleID]
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            try? process.run()
            process.waitUntilExit()

            await MainActor.run {
                AccessibilityPermissionStore.shared.refreshStatus()
                AccessibilityPermissionStore.shared.requestAuthorizationPrompt()
            }
        }
    }

    func openSystemSettings() {
#if os(macOS)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
#endif
    }

    private func beginPollingForStatusChanges() {
        pollingTask?.cancel()
        pollingTask = Task { [weak self] in
            for _ in 0..<30 {
                try? await Task.sleep(nanoseconds: 500_000_000)
                let status = Self.isAccessibilityAuthorized()
                await MainActor.run {
                    guard let self else { return }
                    self.updateAuthorizationStatus(to: status)
                }
                if status {
                    break
                }
            }
        }
    }

    private func updateAuthorizationStatus(to newValue: Bool) {
        guard newValue != isAuthorized else { return }
        isAuthorized = newValue
        if newValue {
            _ = MediaKeyInterceptor.shared.retryTapInstallationNow()
        } else {
            beginPollingForStatusChanges()
        }
    }

    private static func isAccessibilityAuthorized() -> Bool {
#if canImport(ApplicationServices)
        if AppRuntimeEnvironment.isUITesting {
            return true
        }
        return AXIsProcessTrusted()
#else
        return true
#endif
    }
}
