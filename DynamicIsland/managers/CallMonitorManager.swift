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
        "decline",
        "end",
        "hang up",
        "close",
        "audio",
        "video",
        "mute",
        "speaker"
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
                || text == "join" {
                return .answer
            }
            if text == "decline" || text == "end" || text == "end call"
                || text == "hang up" || text == "hangup" || text == "reject"
                || text.contains("decline call") || text.contains("end call") {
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
                // Skip pure duration labels like "00:42".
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

/// Inspects local macOS call notifications / FaceTime UI strictly in volatile memory.
/// Never stores call metadata, phone numbers, or history to disk and never transmits
/// any call details off-device.
@MainActor
final class CallMonitorManager: ObservableObject {
    static let shared = CallMonitorManager()

    @Published private(set) var activeCall: CallInfo?

    private var answerButtonElement: AXUIElement?
    private var hangUpButtonElement: AXUIElement?
    private var pollTimer: Timer?
    private var enabledObserver: AnyCancellable?

    private static let pollInterval: TimeInterval = 0.65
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
        clearInMemoryCallState()
    }

    func answerCall() {
        guard let button = answerButtonElement else { return }
        _ = AXUIElementPerformAction(button, kAXPressAction as CFString)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            self?.refreshCallState()
        }
    }

    func hangUpCall() {
        guard let button = hangUpButtonElement else {
            clearInMemoryCallState()
            return
        }
        _ = AXUIElementPerformAction(button, kAXPressAction as CFString)
        clearInMemoryCallState()
    }

    private func clearInMemoryCallState() {
        answerButtonElement = nil
        hangUpButtonElement = nil
        if activeCall != nil {
            activeCall = nil
        }
    }

    private func refreshCallState() {
        guard Defaults[.enableCallLiveActivity], AXIsProcessTrusted() else {
            clearInMemoryCallState()
            return
        }

        if let detected = inspectTargetApp(bundleIdentifier: "com.apple.notificationcenterui", sourceAppName: "Phone")
            ?? inspectTargetApp(bundleIdentifier: "com.apple.FaceTime", sourceAppName: "FaceTime") {
            answerButtonElement = detected.answerButton
            hangUpButtonElement = detected.hangUpButton
            if activeCall != detected.info {
                activeCall = detected.info
            }
        } else {
            clearInMemoryCallState()
        }
    }

    private struct InspectedCall {
        let info: CallInfo
        let answerButton: AXUIElement?
        let hangUpButton: AXUIElement?
    }

    private func inspectTargetApp(bundleIdentifier: String, sourceAppName: String) -> InspectedCall? {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).first else {
            return nil
        }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, Self.axTimeout)

        guard let windows: [AXUIElement] = copyAXAttribute(kAXWindowsAttribute as CFString, from: appElement),
              !windows.isEmpty else {
            return nil
        }

        for window in windows {
            if let inspected = inspectWindowTree(window, sourceAppName: sourceAppName) {
                return inspected
            }
        }
        return nil
    }

    private func inspectWindowTree(_ root: AXUIElement, sourceAppName: String) -> InspectedCall? {
        var stack: [AXUIElement] = [root]
        var visited = 0
        let maxNodes = 160

        var texts: [String] = []
        var answerButton: AXUIElement?
        var hangUpButton: AXUIElement?

        while let element = stack.popLast(), visited < maxNodes {
            visited += 1
            AXUIElementSetMessagingTimeout(element, Self.axTimeout)

            let role: String = copyAXAttribute(kAXRoleAttribute as CFString, from: element) ?? ""
            let title: String? = copyAXAttribute(kAXTitleAttribute as CFString, from: element)
            let desc: String? = copyAXAttribute(kAXDescriptionAttribute as CFString, from: element)
            let valueStr: String? = copyAXAttribute(kAXValueAttribute as CFString, from: element)
            let identifier: String? = copyAXAttribute(kAXIdentifierAttribute as CFString, from: element)

            if role == (kAXButtonRole as String) {
                switch CallMonitorParser.classifyButtonAction(
                    title: title,
                    description: desc,
                    identifier: identifier
                ) {
                case .answer:
                    if answerButton == nil { answerButton = element }
                case .hangUp:
                    if hangUpButton == nil { hangUpButton = element }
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

            if let children: [AXUIElement] = copyAXAttribute(kAXChildrenAttribute as CFString, from: element) {
                for child in children.reversed() {
                    stack.append(child)
                }
            }
        }

        guard let info = CallMonitorParser.parseCallerDetails(
            from: texts,
            hasAnswerAction: answerButton != nil,
            hasHangUpAction: hangUpButton != nil,
            sourceAppName: sourceAppName
        ) else {
            return nil
        }

        return InspectedCall(info: info, answerButton: answerButton, hangUpButton: hangUpButton)
    }

    private func copyAXAttribute<T>(_ attribute: CFString, from element: AXUIElement) -> T? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard status == .success else { return nil }
        return value as? T
    }
}
