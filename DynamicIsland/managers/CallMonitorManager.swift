/*
 * SPANDIX (derived from Atoll / DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
 * Copyright (C) 2026 Balavardhan Thota
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 */

import AppKit
import ApplicationServices
import Combine
import Defaults
import Foundation

enum CallActionKind: Equatable {
    case answer
    case hangUp
}

struct CallInfo: Equatable {
    let callerName: String
    let phoneNumber: String?
    let stateLabel: String
    let isIncoming: Bool
    let sourceAppName: String
    let canAnswer: Bool
    let canHangUp: Bool
    let isPreview: Bool

    init(
        callerName: String,
        phoneNumber: String?,
        stateLabel: String,
        isIncoming: Bool,
        sourceAppName: String,
        canAnswer: Bool,
        canHangUp: Bool,
        isPreview: Bool = false
    ) {
        self.callerName = callerName
        self.phoneNumber = phoneNumber
        self.stateLabel = stateLabel
        self.isIncoming = isIncoming
        self.sourceAppName = sourceAppName
        self.canAnswer = canAnswer
        self.canHangUp = canHangUp
        self.isPreview = isPreview
    }

    var formattedSubtitle: String {
        if let phoneNumber, !phoneNumber.isEmpty, phoneNumber != callerName {
            return "\(phoneNumber) · \(stateLabel)"
        }
        return stateLabel
    }
}

enum CallMonitorParser {
    private static let ignoredBannerLabels: Set<String> = [
        "facetime",
        "phone",
        "continuity",
        "incoming call",
        "incoming audio call",
        "incoming video call",
        "facetime audio",
        "facetime video",
        "iphone cellular call",
        "from your iphone",
        "using your iphone",
        "calling",
        "calling...",
        "ringing",
        "connecting",
        "accept",
        "answer",
        "lift",
        "pick up",
        "decline",
        "end",
        "end call",
        "hang up",
        "close",
        "dismiss",
        "audio",
        "video",
        "mute",
        "speaker",
        "notification center",
        "notifications"
    ]

    static func classifyButtonAction(
        title: String?,
        description: String?,
        identifier: String? = nil
    ) -> CallActionKind? {
        let candidates = [title, description, identifier]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }

        for text in candidates {
            if text == "accept" || text == "answer" || text == "lift" || text == "pick up"
                || text.contains("accept call") || text.contains("answer call")
                || text == "join" || text.contains("name:accept") || text.contains("name:answer") {
                return .answer
            }
            if text == "decline" || text == "end" || text == "end call"
                || text == "hang up" || text == "hangup" || text == "reject"
                || text.contains("decline call") || text.contains("end call")
                || text.contains("name:decline") || text.contains("name:end") {
                return .hangUp
            }
        }
        return nil
    }

    static func looksLikePhoneNumber(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        // Avoid treating elapsed timers like "01:23" as a phone number.
        if trimmed.contains(":") && !trimmed.contains("+") {
            return false
        }

        let allowed = CharacterSet(charactersIn: "+0123456789()- .")
        guard trimmed.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            return false
        }

        let digitCount = trimmed.unicodeScalars.filter { CharacterSet.decimalDigits.contains($0) }.count
        return digitCount >= 7 && digitCount <= 16
    }

    static func parseCallerDetails(
        from rawTexts: [String],
        hasAnswerAction: Bool,
        hasHangUpAction: Bool,
        sourceAppName: String = "Phone"
    ) -> CallInfo? {
        guard hasAnswerAction || hasHangUpAction else { return nil }

        let cleanedTexts = rawTexts
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let loweredJoined = cleanedTexts.joined(separator: " ").lowercased()
        let looksLikeCall = loweredJoined.contains("call")
            || loweredJoined.contains("facetime")
            || loweredJoined.contains("iphone")
            || loweredJoined.contains("ringing")
            || loweredJoined.contains("cellular")
            || hasAnswerAction

        guard looksLikeCall else { return nil }

        var phoneNumber: String?
        var callerName: String?
        var detectedState: String?

        for text in cleanedTexts {
            let lower = text.lowercased()

            if lower.contains("incoming") || lower.contains("ringing") {
                detectedState = String(localized: "Incoming Call")
            } else if lower.contains("calling") || lower.contains("connecting") {
                detectedState = String(localized: "Calling")
            }

            if phoneNumber == nil, looksLikePhoneNumber(text) {
                phoneNumber = text
                continue
            }

            if !ignoredBannerLabels.contains(lower), callerName == nil {
                if text.range(of: "^\\d{1,2}:\\d{2}(:\\d{2})?$", options: .regularExpression) == nil {
                    callerName = text
                }
            }
        }

        if callerName == nil, let phoneNumber {
            callerName = phoneNumber
        }

        guard let resolvedName = callerName, !resolvedName.isEmpty else {
            return nil
        }

        let isIncoming = hasAnswerAction
        let fallbackState = isIncoming
            ? String(localized: "Incoming Call")
            : String(localized: "Active Call")

        return CallInfo(
            callerName: resolvedName,
            phoneNumber: phoneNumber,
            stateLabel: detectedState ?? fallbackState,
            isIncoming: isIncoming,
            sourceAppName: sourceAppName,
            canAnswer: hasAnswerAction,
            canHangUp: hasHangUpAction
        )
    }
}

/// Inspects local macOS call notifications / FaceTime / Phone UI strictly in volatile memory.
/// Never writes call metadata, phone numbers, or history to disk and never transmits any
/// call details off-device.
@MainActor
final class CallMonitorManager: ObservableObject {
    static let shared = CallMonitorManager()

    @Published private(set) var activeCall: CallInfo?
    @Published private(set) var hasAccessibilityPermission: Bool = AXIsProcessTrusted()

    private struct AXActionTarget {
        let element: AXUIElement
        let action: CFString
    }

    private var answerTarget: AXActionTarget?
    private var hangUpTarget: AXActionTarget?
    private var pollTimer: Timer?
    private var previewDismissTask: Task<Void, Never>?
    private var enabledObserver: AnyCancellable?

    private static let pollInterval: TimeInterval = 0.6
    private static let axTimeout: Float = 0.35

    private init() {
        enabledObserver = Defaults.publisher(.enableCallLiveActivity, options: [.initial])
            .receive(on: DispatchQueue.main)
            .sink { [weak self] change in
                if change.newValue {
                    self?.startMonitoring()
                } else {
                    self?.stopMonitoring()
                }
            }
    }

    func refreshAccessibilityStatus() {
        hasAccessibilityPermission = AXIsProcessTrusted()
    }

    func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        refreshAccessibilityStatus()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.refreshAccessibilityStatus()
            self?.refreshCallState()
        }
    }

    func startMonitoring() {
        guard Defaults[.enableCallLiveActivity] else {
            stopMonitoring()
            return
        }
        guard pollTimer == nil else { return }

        pollTimer = Timer.scheduledTimer(withTimeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshCallState()
            }
        }
        refreshCallState()
    }

    func stopMonitoring() {
        pollTimer?.invalidate()
        pollTimer = nil
        previewDismissTask?.cancel()
        previewDismissTask = nil
        clearInMemoryCallState()
    }

    func triggerTestPreview() {
        previewDismissTask?.cancel()
        answerTarget = nil
        hangUpTarget = nil
        activeCall = CallInfo(
            callerName: String(localized: "Preview Caller"),
            phoneNumber: "+1 (555) 014-8920",
            stateLabel: String(localized: "Incoming Call (Preview)"),
            isIncoming: true,
            sourceAppName: "Phone",
            canAnswer: true,
            canHangUp: true,
            isPreview: true
        )
        previewDismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled else { return }
            self?.dismissPreview()
        }
    }

    func dismissPreview() {
        previewDismissTask?.cancel()
        previewDismissTask = nil
        if activeCall?.isPreview == true {
            clearInMemoryCallState()
        }
    }

    func answerCall() {
        if activeCall?.isPreview == true {
            previewDismissTask?.cancel()
            activeCall = CallInfo(
                callerName: String(localized: "Preview Caller"),
                phoneNumber: "+1 (555) 014-8920",
                stateLabel: String(localized: "Connected (Preview)"),
                isIncoming: false,
                sourceAppName: "Phone",
                canAnswer: false,
                canHangUp: true,
                isPreview: true
            )
            previewDismissTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(4))
                guard !Task.isCancelled else { return }
                self?.dismissPreview()
            }
            return
        }

        guard let target = answerTarget else { return }
        _ = AXUIElementPerformAction(target.element, target.action)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.refreshCallState()
        }
    }

    func hangUpCall() {
        if activeCall?.isPreview == true {
            dismissPreview()
            return
        }

        guard let target = hangUpTarget else {
            clearInMemoryCallState()
            return
        }
        _ = AXUIElementPerformAction(target.element, target.action)
        clearInMemoryCallState()
    }

    private func clearInMemoryCallState() {
        answerTarget = nil
        hangUpTarget = nil
        if activeCall != nil {
            activeCall = nil
        }
    }

    private func refreshCallState() {
        let trusted = AXIsProcessTrusted()
        if hasAccessibilityPermission != trusted {
            hasAccessibilityPermission = trusted
        }

        // Preserve an explicit Settings preview until it is dismissed or times out.
        if activeCall?.isPreview == true {
            return
        }

        guard Defaults[.enableCallLiveActivity], trusted else {
            clearInMemoryCallState()
            return
        }

        let targetApps: [(bundleID: String, label: String)] = [
            ("com.apple.notificationcenterui", "Phone"),
            ("com.apple.Phone", "Phone"),
            ("com.apple.InCallService", "Phone"),
            ("com.apple.FaceTime", "FaceTime")
        ]

        for target in targetApps {
            if let detected = inspectTargetApp(bundleIdentifier: target.bundleID, sourceAppName: target.label) {
                answerTarget = detected.answerTarget
                hangUpTarget = detected.hangUpTarget
                if activeCall != detected.info {
                    activeCall = detected.info
                }
                return
            }
        }

        clearInMemoryCallState()
    }

    private struct InspectedCall {
        let info: CallInfo
        let answerTarget: AXActionTarget?
        let hangUpTarget: AXActionTarget?
    }

    private func inspectTargetApp(bundleIdentifier: String, sourceAppName: String) -> InspectedCall? {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).first else {
            return nil
        }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, Self.axTimeout)

        var roots: [AXUIElement] = copyAXAttribute(kAXWindowsAttribute as CFString, from: appElement) ?? []
        if let appChildren: [AXUIElement] = copyAXAttribute(kAXChildrenAttribute as CFString, from: appElement) {
            roots.append(contentsOf: appChildren)
        }

        for root in roots {
            if let inspected = inspectElementTree(root, sourceAppName: sourceAppName) {
                return inspected
            }
        }
        return nil
    }

    private func inspectElementTree(_ root: AXUIElement, sourceAppName: String) -> InspectedCall? {
        // Use BFS so shallow notification banners are reached before deep nested subtrees.
        var queue: [AXUIElement] = [root]
        var cursor = 0
        let maxNodes = 600

        var texts: [String] = []
        var answerTarget: AXActionTarget?
        var hangUpTarget: AXActionTarget?

        while cursor < queue.count && cursor < maxNodes {
            let element = queue[cursor]
            cursor += 1
            AXUIElementSetMessagingTimeout(element, Self.axTimeout)

            let role: String = copyAXAttribute(kAXRoleAttribute as CFString, from: element) ?? ""
            let subrole: String = copyAXAttribute(kAXSubroleAttribute as CFString, from: element) ?? ""
            let title: String? = copyAXAttribute(kAXTitleAttribute as CFString, from: element)
            let desc: String? = copyAXAttribute(kAXDescriptionAttribute as CFString, from: element)
            let valueStr: String? = copyAXAttribute(kAXValueAttribute as CFString, from: element)
            let identifier: String? = copyAXAttribute(kAXIdentifierAttribute as CFString, from: element)

            if role == (kAXButtonRole as String) || role == (kAXMenuItemRole as String) {
                switch CallMonitorParser.classifyButtonAction(
                    title: title,
                    description: desc,
                    identifier: identifier
                ) {
                case .answer:
                    if answerTarget == nil {
                        answerTarget = AXActionTarget(element: element, action: kAXPressAction as CFString)
                    }
                case .hangUp:
                    if hangUpTarget == nil {
                        hangUpTarget = AXActionTarget(element: element, action: kAXPressAction as CFString)
                    }
                case nil:
                    break
                }
            } else {
                for candidate in [title, valueStr, desc] {
                    if let candidate, !candidate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        texts.append(candidate)
                    }
                }
            }

            // Modern macOS Notification Center banners also expose custom AXActions directly on the alert/banner node.
            if subrole.contains("NotificationCenter") || role == (kAXGroupRole as String) {
                if let actionNames = copyActionNames(from: element) {
                    for actionName in actionNames {
                        switch CallMonitorParser.classifyButtonAction(title: actionName, description: nil) {
                        case .answer:
                            if answerTarget == nil {
                                answerTarget = AXActionTarget(element: element, action: actionName as CFString)
                            }
                        case .hangUp:
                            if hangUpTarget == nil {
                                hangUpTarget = AXActionTarget(element: element, action: actionName as CFString)
                            }
                        case nil:
                            break
                        }
                    }
                }
            }

            if let children: [AXUIElement] = copyAXAttribute(kAXChildrenAttribute as CFString, from: element) {
                queue.append(contentsOf: children)
            }
        }

        guard let info = CallMonitorParser.parseCallerDetails(
            from: texts,
            hasAnswerAction: answerTarget != nil,
            hasHangUpAction: hangUpTarget != nil,
            sourceAppName: sourceAppName
        ) else {
            return nil
        }

        return InspectedCall(info: info, answerTarget: answerTarget, hangUpTarget: hangUpTarget)
    }

    private func copyActionNames(from element: AXUIElement) -> [String]? {
        var names: CFArray?
        let status = AXUIElementCopyActionNames(element, &names)
        guard status == .success else { return nil }
        return names as? [String]
    }

    private func copyAXAttribute<T>(_ attribute: CFString, from element: AXUIElement) -> T? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard status == .success else { return nil }
        return value as? T
    }
}
