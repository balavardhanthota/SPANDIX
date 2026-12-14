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
    let connectedAt: Date?
    let isPreview: Bool

    init(
        callerName: String,
        phoneNumber: String?,
        stateLabel: String,
        isIncoming: Bool,
        sourceAppName: String,
        canAnswer: Bool,
        canHangUp: Bool,
        connectedAt: Date? = nil,
        isPreview: Bool = false
    ) {
        self.callerName = callerName
        self.phoneNumber = phoneNumber
        self.stateLabel = stateLabel
        self.isIncoming = isIncoming
        self.sourceAppName = sourceAppName
        self.canAnswer = canAnswer
        self.canHangUp = canHangUp
        self.connectedAt = connectedAt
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
        "phone call",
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
        "facetime notification",
        "phone notification",
        "notification center",
        "notifications",
        "time sensitive",
        "now",
        "today",
        "yesterday"
    ]

    static func classifyButtonAction(
        title: String?,
        description: String?,
        identifier: String? = nil,
        help: String? = nil
    ) -> CallActionKind? {
        let candidates = [title, description, help, identifier]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }

        for text in candidates {
            let normalizedName = text.replacingOccurrences(of: "name: ", with: "name:")
            if text == "accept" || text == "answer" || text == "lift" || text == "pick up"
                || text.contains("accept call") || text.contains("answer call")
                || text.contains("accept audio") || text.contains("answer audio")
                || text.contains("accept video") || text.contains("answer video")
                || text == "join" || text.contains("phone.fill") || text.contains("phone.arrow")
                || text.hasPrefix("accept ") || text.hasPrefix("answer ")
                || text.contains("acceptpopup") || text.contains("answerpopup")
                || normalizedName.contains("name:accept") || normalizedName.contains("name:answer")
                || normalizedName.contains("name:join") {
                return .answer
            }
            if text == "decline" || text == "end" || text == "end call"
                || text == "hang up" || text == "hangup" || text == "reject"
                || text.contains("decline call") || text.contains("end call")
                || text.contains("send to voicemail") || text.contains("voicemail")
                || text.contains("phone.down")
                || text.hasPrefix("decline ") || text.hasPrefix("hang up ")
                || text.contains("declinepopup") || text.contains("hanguppopup")
                || normalizedName.contains("name:decline") || normalizedName.contains("name:end")
                || normalizedName.contains("name:hang") || normalizedName.contains("name:reject") {
                return .hangUp
            }
        }
        return nil
    }

    static func containsExplicitIncomingCallSignal(in rawTexts: [String]) -> Bool {
        let lowered = rawTexts.joined(separator: " ").lowercased()
        return lowered.contains("from your iphone")
            || lowered.contains("using your iphone")
            || lowered.contains("iphone cellular call")
            || lowered.contains("incoming call")
            || lowered.contains("incoming audio call")
            || lowered.contains("incoming video call")
            || lowered.contains("facetime audio")
            || lowered.contains("facetime video")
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

    static func parseElapsedDuration(from rawTexts: [String]) -> TimeInterval? {
        for text in rawTexts {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.range(of: "^\\d{1,2}:\\d{2}(:\\d{2})?$", options: .regularExpression) != nil else {
                continue
            }
            let parts = trimmed.split(separator: ":").compactMap { Int($0) }
            if parts.count == 2 {
                return TimeInterval(parts[0] * 60 + parts[1])
            }
            if parts.count == 3 {
                return TimeInterval(parts[0] * 3600 + parts[1] * 60 + parts[2])
            }
        }
        return nil
    }

    static func formatTalkDuration(_ elapsed: TimeInterval) -> String {
        let totalSeconds = max(0, Int(elapsed.rounded(.down)))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }

    static func parseCallerDetails(
        from rawTexts: [String],
        hasAnswerAction: Bool,
        hasHangUpAction: Bool,
        sourceAppName: String = "Phone",
        now: Date = Date()
    ) -> CallInfo? {
        guard hasAnswerAction || hasHangUpAction else { return nil }

        // Expand VoiceOver summary strings like "Phone, Chintu 😍, From Your iPhone"
        // when one segment is a known call banner label.
        var expandedTexts: [String] = []
        for raw in rawTexts {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if trimmed.contains(", ") {
                let parts = trimmed
                    .components(separatedBy: ", ")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                if parts.count > 1 && parts.contains(where: { ignoredBannerLabels.contains($0.lowercased()) }) {
                    expandedTexts.append(contentsOf: parts)
                    continue
                }
            }
            expandedTexts.append(trimmed)
        }

        let cleanedTexts = expandedTexts
            .filter { !$0.isEmpty }

        let loweredJoined = cleanedTexts.joined(separator: " ").lowercased()
        let parsedDuration = parseElapsedDuration(from: cleanedTexts)
        let looksLikeCall = loweredJoined.contains("call")
            || loweredJoined.contains("facetime")
            || loweredJoined.contains("iphone")
            || loweredJoined.contains("ringing")
            || loweredJoined.contains("cellular")
            || (hasHangUpAction && parsedDuration != nil)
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
        let isWaitingDial = (detectedState == String(localized: "Calling")) && parsedDuration == nil
        let connectedAt: Date? = (!isIncoming && !isWaitingDial)
            ? now.addingTimeInterval(-(parsedDuration ?? 0))
            : nil
        let fallbackState = isIncoming
            ? String(localized: "Incoming Call")
            : String(localized: "On Call")

        return CallInfo(
            callerName: resolvedName,
            phoneNumber: phoneNumber,
            stateLabel: detectedState ?? fallbackState,
            isIncoming: isIncoming,
            sourceAppName: sourceAppName,
            canAnswer: hasAnswerAction,
            canHangUp: hasHangUpAction,
            connectedAt: connectedAt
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
    private var accessibilityObserver: AnyCancellable?
    private var activeCallStartedAt: Date?
    private var lastCallerIdentity: (name: String, phone: String?)?

    private static let activePollInterval: TimeInterval = 0.6
    private static let idlePollInterval: TimeInterval = 2.0
    private static let axTimeout: Float = 0.35
    private var currentPollInterval: TimeInterval = idlePollInterval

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

        accessibilityObserver = AccessibilityPermissionStore.shared.$isAuthorized
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] granted in
                guard let self else { return }
                self.hasAccessibilityPermission = granted
                if granted, Defaults[.enableCallLiveActivity] {
                    self.refreshCallState()
                }
            }
    }

    func refreshAccessibilityStatus() {
        AccessibilityPermissionStore.shared.refreshStatus()
        hasAccessibilityPermission = AXIsProcessTrusted()
        if hasAccessibilityPermission, Defaults[.enableCallLiveActivity] {
            refreshCallState()
        }
    }

    func requestAccessibilityPermission() {
        AccessibilityPermissionStore.shared.resetStaleGrantAndPrompt()
        refreshAccessibilityStatus()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.refreshAccessibilityStatus()
        }
    }

    func startMonitoring() {
        guard Defaults[.enableCallLiveActivity] else {
            stopMonitoring()
            return
        }
        guard pollTimer == nil else { return }

        schedulePollTimer(interval: activeCall != nil ? Self.activePollInterval : Self.idlePollInterval)
        refreshCallState()
    }

    private func schedulePollTimer(interval: TimeInterval) {
        pollTimer?.invalidate()
        currentPollInterval = interval
        let timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshCallState()
            }
        }
        timer.tolerance = interval * 0.25
        pollTimer = timer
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
        activeCallStartedAt = nil
        activeCall = CallInfo(
            callerName: String(localized: "Preview Caller"),
            phoneNumber: "+1 (555) 014-8920",
            stateLabel: String(localized: "Incoming Call (Preview)"),
            isIncoming: true,
            sourceAppName: "Phone",
            canAnswer: true,
            canHangUp: true,
            connectedAt: nil,
            isPreview: true
        )
        previewDismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(10))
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
            let connectedTime = Date()
            activeCallStartedAt = connectedTime
            activeCall = CallInfo(
                callerName: String(localized: "Preview Caller"),
                phoneNumber: "+1 (555) 014-8920",
                stateLabel: String(localized: "On Call (Preview)"),
                isIncoming: false,
                sourceAppName: "Phone",
                canAnswer: false,
                canHangUp: true,
                connectedAt: connectedTime,
                isPreview: true
            )
            previewDismissTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(12))
                guard !Task.isCancelled else { return }
                self?.dismissPreview()
            }
            return
        }

        guard let target = answerTarget else { return }
        _ = AXUIElementPerformAction(target.element, target.action)
        activeCallStartedAt = Date()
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
        activeCallStartedAt = nil
        lastCallerIdentity = nil
        if activeCall != nil {
            activeCall = nil
        }
    }

    private func refreshCallState() {
        let trusted = AXIsProcessTrusted()
        if hasAccessibilityPermission != trusted {
            hasAccessibilityPermission = trusted
        }

        // Preserve an explicit Settings preview until dismissed or timed out.
        if activeCall?.isPreview == true {
            return
        }

        guard Defaults[.enableCallLiveActivity], trusted else {
            clearInMemoryCallState()
            return
        }

        let targetApps: [(bundleID: String, label: String, includeMenuBar: Bool)] = [
            ("com.apple.notificationcenterui", "Phone", false),
            ("com.apple.UserNotificationCenter", "Phone", false),
            ("com.apple.FaceTime.FaceTimeNotificationExtension", "Phone", false),
            ("com.apple.mobilephone", "Phone", true),
            ("com.apple.Phone", "Phone", false),
            ("com.apple.InCallService", "Phone", false),
            ("com.apple.FaceTime", "FaceTime", true),
            ("com.apple.controlcenter", "Phone", true)
        ]

        let onScreenCandidates = discoverOnScreenCallWindowProcesses(excluding: [])
        let hasActivePhoneOrFaceTimeApp = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.FaceTime").isEmpty
            || !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Phone").isEmpty
            || !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.mobilephone").isEmpty
            || !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.InCallService").isEmpty

        guard activeCall != nil || hasActivePhoneOrFaceTimeApp || !onScreenCandidates.isEmpty else {
            clearInMemoryCallState()
            if currentPollInterval != Self.idlePollInterval {
                schedulePollTimer(interval: Self.idlePollInterval)
            }
            return
        }

        var inspectedPIDs: Set<pid_t> = []

        for target in targetApps {
            for app in NSRunningApplication.runningApplications(withBundleIdentifier: target.bundleID) {
                inspectedPIDs.insert(app.processIdentifier)
                if let detected = inspectProcess(
                    pid: app.processIdentifier,
                    sourceAppName: target.label,
                    includeMenuBar: target.includeMenuBar
                ) {
                    applyDetectedCall(detected)
                    return
                }
            }
        }

        // Also inspect any on-screen Notification Center / Phone / FaceTime helper PID
        // reported locally by CoreGraphics window metadata.
        for candidate in onScreenCandidates where !inspectedPIDs.contains(candidate.pid) {
            if let detected = inspectProcess(
                pid: candidate.pid,
                sourceAppName: candidate.label,
                includeMenuBar: false
            ) {
                applyDetectedCall(detected)
                return
            }
        }

        clearInMemoryCallState()
        if currentPollInterval != Self.idlePollInterval {
            schedulePollTimer(interval: Self.idlePollInterval)
        }
    }

    private func applyDetectedCall(_ detected: InspectedCall) {
        answerTarget = detected.answerTarget
        hangUpTarget = detected.hangUpTarget

        let info = stabilizedCallInfo(from: detected.info)
        if activeCall != info {
            activeCall = info
        }
        if currentPollInterval != Self.activePollInterval {
            schedulePollTimer(interval: Self.activePollInterval)
        }
    }

    private func discoverOnScreenCallWindowProcesses(excluding existingPIDs: Set<pid_t>) -> [(pid: pid_t, label: String)] {
        guard let windowList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        var seen = existingPIDs
        var matches: [(pid: pid_t, label: String)] = []

        for info in windowList {
            guard let pidNumber = info[kCGWindowOwnerPID as String] as? NSNumber else { continue }
            let pid = pid_t(pidNumber.int32Value)
            guard pid > 0, !seen.contains(pid) else { continue }
            guard let ownerName = (info[kCGWindowOwnerName as String] as? String)?.lowercased() else { continue }

            let label: String?
            if ownerName.contains("facetime") {
                label = "FaceTime"
            } else if ownerName.contains("notification")
                        || ownerName.contains("phone")
                        || ownerName.contains("incall")
                        || ownerName.contains("continuity") {
                label = "Phone"
            } else {
                label = nil
            }

            if let label {
                seen.insert(pid)
                matches.append((pid: pid, label: label))
            }
        }
        return matches
    }

    private func stabilizedCallInfo(from detected: CallInfo) -> CallInfo {
        if detected.isIncoming {
            lastCallerIdentity = (detected.callerName, detected.phoneNumber)
            activeCallStartedAt = nil
            return detected
        }

        // Preserve caller name/phone number learned during ringing if active window omits it.
        let resolvedName: String = {
            if let last = lastCallerIdentity,
               detected.callerName.lowercased() == "call" || detected.callerName.lowercased() == "active call" {
                return last.name
            }
            return detected.callerName
        }()
        let resolvedPhone = detected.phoneNumber ?? lastCallerIdentity?.phone
        lastCallerIdentity = (resolvedName, resolvedPhone)

        if let parsedConnectedAt = detected.connectedAt {
            if let existing = activeCallStartedAt {
                // Only re-anchor if OS elapsed time differs materially (> 2.5s), otherwise avoid jitter.
                if abs(existing.timeIntervalSince(parsedConnectedAt)) > 2.5 {
                    activeCallStartedAt = parsedConnectedAt
                }
            } else {
                activeCallStartedAt = parsedConnectedAt
            }
        }

        return CallInfo(
            callerName: resolvedName,
            phoneNumber: resolvedPhone,
            stateLabel: detected.stateLabel,
            isIncoming: detected.isIncoming,
            sourceAppName: detected.sourceAppName,
            canAnswer: detected.canAnswer,
            canHangUp: detected.canHangUp,
            connectedAt: activeCallStartedAt,
            isPreview: detected.isPreview
        )
    }

    private struct InspectedCall {
        let info: CallInfo
        let answerTarget: AXActionTarget?
        let hangUpTarget: AXActionTarget?
    }

    private func inspectProcess(
        pid: pid_t,
        sourceAppName: String,
        includeMenuBar: Bool
    ) -> InspectedCall? {
        let appElement = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(appElement, Self.axTimeout)

        var roots: [AXUIElement] = copyAXAttribute(kAXWindowsAttribute as CFString, from: appElement) ?? []
        if let appChildren: [AXUIElement] = copyAXAttribute(kAXChildrenAttribute as CFString, from: appElement) {
            roots.append(contentsOf: appChildren)
        }
        if includeMenuBar, let menuBar: AXUIElement = copyAXAttribute(kAXMenuBarAttribute as CFString, from: appElement) {
            roots.append(menuBar)
        }

        for root in roots {
            // Isolate Notification Center banners/alerts so unrelated notifications never
            // pollute caller metadata or exhaust a tiny global node budget.
            let bannerContainers = findBannerContainers(under: root, maxNodes: 1600)
            for container in bannerContainers {
                if let inspected = evaluateContainerTree(container, sourceAppName: sourceAppName, maxNodes: 800) {
                    return inspected
                }
            }
            if let inspected = evaluateContainerTree(root, sourceAppName: sourceAppName, maxNodes: 1500) {
                return inspected
            }
        }
        return nil
    }

    private func findBannerContainers(under root: AXUIElement, maxNodes: Int) -> [AXUIElement] {
        var queue: [AXUIElement] = [root]
        var cursor = 0
        var banners: [AXUIElement] = []

        while cursor < queue.count && cursor < maxNodes {
            let element = queue[cursor]
            cursor += 1
            AXUIElementSetMessagingTimeout(element, Self.axTimeout)

            let subrole: String = copyAXAttribute(kAXSubroleAttribute as CFString, from: element) ?? ""
            let isStackContainer = subrole.hasSuffix("Stack")
                || subrole.contains("BannerStack")
                || subrole.contains("AlertStack")
            if !isStackContainer
                && (subrole.contains("NotificationCenterBanner")
                    || subrole.contains("NotificationCenterAlert")
                    || subrole.contains("Banner")
                    || subrole.contains("Alert")) {
                banners.append(element)
                continue
            }

            if let children: [AXUIElement] = copyAXAttribute(kAXChildrenAttribute as CFString, from: element) {
                queue.append(contentsOf: children)
            }
        }
        return banners
    }

    private func evaluateContainerTree(
        _ root: AXUIElement,
        sourceAppName: String,
        maxNodes: Int
    ) -> InspectedCall? {
        var queue: [AXUIElement] = [root]
        var cursor = 0

        var leafTexts: [String] = []
        var fallbackContainerTexts: [String] = []
        var answerTarget: AXActionTarget?
        var hangUpTarget: AXActionTarget?
        var unmatchedActionButtons: [(element: AXUIElement, role: String, action: CFString)] = []

        while cursor < queue.count && cursor < maxNodes {
            let element = queue[cursor]
            cursor += 1
            AXUIElementSetMessagingTimeout(element, Self.axTimeout)

            let role: String = copyAXAttribute(kAXRoleAttribute as CFString, from: element) ?? ""
            let subrole: String = copyAXAttribute(kAXSubroleAttribute as CFString, from: element) ?? ""
            let title: String? = copyAXAttribute(kAXTitleAttribute as CFString, from: element)
            let desc: String? = copyAXAttribute(kAXDescriptionAttribute as CFString, from: element)
            let help: String? = copyAXAttribute(kAXHelpAttribute as CFString, from: element)
            let valueStr: String? = copyAXAttribute(kAXValueAttribute as CFString, from: element)
            let identifier: String? = copyAXAttribute(kAXIdentifierAttribute as CFString, from: element)
            let children: [AXUIElement] = copyAXAttribute(kAXChildrenAttribute as CFString, from: element) ?? []

            let isInteractiveRole = role == (kAXButtonRole as String)
                || role == (kAXMenuItemRole as String)
                || role == (kAXMenuButtonRole as String)
                || role == (kAXPopUpButtonRole as String)

            if isInteractiveRole {
                let childLabels = childImageOrTextLabels(from: children)
                let combinedDescription = ([desc] + childLabels)
                    .compactMap { $0 }
                    .joined(separator: " ")

                switch CallMonitorParser.classifyButtonAction(
                    title: title,
                    description: combinedDescription.isEmpty ? nil : combinedDescription,
                    identifier: identifier,
                    help: help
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
                    if let actionNames = copyActionNames(from: element),
                       actionNames.contains(kAXPressAction as String) {
                        unmatchedActionButtons.append((element: element, role: role, action: kAXPressAction as CFString))
                    } else if role == (kAXMenuButtonRole as String) || role == (kAXButtonRole as String) {
                        unmatchedActionButtons.append((element: element, role: role, action: kAXPressAction as CFString))
                    }
                }
            } else if role == (kAXStaticTextRole as String)
                        || role == (kAXTextFieldRole as String)
                        || role == "AXHeading" {
                for candidate in [valueStr, title, desc] {
                    if let candidate {
                        let trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            leafTexts.append(trimmed)
                        }
                    }
                }
            } else {
                for candidate in [title, valueStr, desc] {
                    if let candidate {
                        let trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            fallbackContainerTexts.append(trimmed)
                        }
                    }
                }
            }

            if subrole.contains("NotificationCenter")
                || role == (kAXGroupRole as String)
                || isInteractiveRole {
                if let actionNames = copyActionNames(from: element) {
                    for actionName in actionNames where actionName != (kAXPressAction as String) {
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

            if !children.isEmpty {
                queue.append(contentsOf: children)
            }
        }

        let orderedTexts = leafTexts.isEmpty ? fallbackContainerTexts : (leafTexts + fallbackContainerTexts)

        // Fallback for Notification Center Continuity call banners with unlabeled
        // icon-only buttons (green phone pill + red split decline pill):
        if CallMonitorParser.containsExplicitIncomingCallSignal(in: orderedTexts) {
            if answerTarget == nil, hangUpTarget == nil, unmatchedActionButtons.count >= 2 {
                if let menuButton = unmatchedActionButtons.first(where: { $0.role == (kAXMenuButtonRole as String) || $0.role == (kAXPopUpButtonRole as String) }),
                   let acceptButton = unmatchedActionButtons.first(where: { !CFEqual($0.element, menuButton.element) }) {
                    answerTarget = AXActionTarget(element: acceptButton.element, action: acceptButton.action)
                    hangUpTarget = AXActionTarget(element: menuButton.element, action: menuButton.action)
                } else {
                    answerTarget = AXActionTarget(element: unmatchedActionButtons[0].element, action: unmatchedActionButtons[0].action)
                    hangUpTarget = AXActionTarget(element: unmatchedActionButtons[1].element, action: unmatchedActionButtons[1].action)
                }
            } else if answerTarget != nil, hangUpTarget == nil,
                      let declineFallback = unmatchedActionButtons.first(where: { $0.role == (kAXMenuButtonRole as String) || $0.role == (kAXPopUpButtonRole as String) })
                        ?? unmatchedActionButtons.first {
                hangUpTarget = AXActionTarget(element: declineFallback.element, action: declineFallback.action)
            } else if hangUpTarget != nil, answerTarget == nil,
                      let acceptFallback = unmatchedActionButtons.first(where: { $0.role != (kAXMenuButtonRole as String) && $0.role != (kAXPopUpButtonRole as String) })
                        ?? unmatchedActionButtons.first {
                answerTarget = AXActionTarget(element: acceptFallback.element, action: acceptFallback.action)
            }
        }

        guard let info = CallMonitorParser.parseCallerDetails(
            from: orderedTexts,
            hasAnswerAction: answerTarget != nil,
            hasHangUpAction: hangUpTarget != nil,
            sourceAppName: sourceAppName
        ) else {
            return nil
        }

        return InspectedCall(info: info, answerTarget: answerTarget, hangUpTarget: hangUpTarget)
    }

    private func childImageOrTextLabels(from children: [AXUIElement]) -> [String] {
        var labels: [String] = []
        for child in children.prefix(6) {
            AXUIElementSetMessagingTimeout(child, Self.axTimeout)
            for attr in [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute, kAXHelpAttribute, kAXIdentifierAttribute] {
                if let str: String = copyAXAttribute(attr as CFString, from: child) {
                    let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        labels.append(trimmed)
                    }
                }
            }
        }
        return labels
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
