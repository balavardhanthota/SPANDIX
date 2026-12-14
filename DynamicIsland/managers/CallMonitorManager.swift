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
import Contacts
import Defaults
import Foundation

enum CallActionKind: Equatable {
    case answer
    case hangUp
    case mute
    case video
    case keypad
    case more
}

struct CallInfo: Equatable {
    let callerName: String
    let phoneNumber: String?
    let stateLabel: String
    let isIncoming: Bool
    let sourceAppName: String
    let canAnswer: Bool
    let canHangUp: Bool
    let canMute: Bool
    let isMuted: Bool
    let canSwitchToVideo: Bool
    let canOpenKeypad: Bool
    let canOpenMore: Bool
    let connectedAt: Date?
    let isPreview: Bool
    let contactThumbnailData: Data?

    init(
        callerName: String,
        phoneNumber: String?,
        stateLabel: String,
        isIncoming: Bool,
        sourceAppName: String,
        canAnswer: Bool,
        canHangUp: Bool,
        canMute: Bool = false,
        isMuted: Bool = false,
        canSwitchToVideo: Bool = false,
        canOpenKeypad: Bool = false,
        canOpenMore: Bool = false,
        connectedAt: Date? = nil,
        isPreview: Bool = false,
        contactThumbnailData: Data? = nil
    ) {
        self.callerName = callerName
        self.phoneNumber = phoneNumber
        self.stateLabel = stateLabel
        self.isIncoming = isIncoming
        self.sourceAppName = sourceAppName
        self.canAnswer = canAnswer
        self.canHangUp = canHangUp
        self.canMute = canMute
        self.isMuted = isMuted
        self.canSwitchToVideo = canSwitchToVideo
        self.canOpenKeypad = canOpenKeypad
        self.canOpenMore = canOpenMore
        self.connectedAt = connectedAt
        self.isPreview = isPreview
        self.contactThumbnailData = contactThumbnailData
    }

    var formattedSubtitle: String {
        if let phoneNumber, !phoneNumber.isEmpty, phoneNumber != callerName {
            return "\(phoneNumber) · \(stateLabel)"
        }
        return stateLabel
    }

    func withContactEnrichment(
        callerName: String? = nil,
        phoneNumber: String? = nil,
        thumbnailData: Data? = nil
    ) -> CallInfo {
        CallInfo(
            callerName: callerName ?? self.callerName,
            phoneNumber: phoneNumber ?? self.phoneNumber,
            stateLabel: stateLabel,
            isIncoming: isIncoming,
            sourceAppName: sourceAppName,
            canAnswer: canAnswer,
            canHangUp: canHangUp,
            canMute: canMute,
            isMuted: isMuted,
            canSwitchToVideo: canSwitchToVideo,
            canOpenKeypad: canOpenKeypad,
            canOpenMore: canOpenMore,
            connectedAt: connectedAt,
            isPreview: isPreview,
            contactThumbnailData: thumbnailData ?? self.contactThumbnailData
        )
    }
}

enum CallMonitorParser {
    private static let ignoredBannerLabels: Set<String> = [
        "facetime",
        "facetime notification",
        "phone",
        "phone notification",
        "phone call",
        "continuity",
        "incoming call",
        "incoming audio call",
        "incoming video call",
        "facetime audio",
        "facetime video",
        "iphone cellular call",
        "from your iphone",
        "from your iphone...",
        "from your iphone…",
        "from your ip...",
        "from your ip…",
        "using your iphone",
        "using your iphone...",
        "using your iphone…",
        "using your ip...",
        "using your ip…",
        "calling",
        "calling...",
        "calling…",
        "dialing",
        "dialing...",
        "dialing…",
        "ringing",
        "connecting",
        "connecting...",
        "connecting…",
        "accept",
        "accept options",
        "answer",
        "lift",
        "pick up",
        "decline",
        "decline options",
        "end",
        "end call",
        "hang up",
        "close",
        "dismiss",
        "audio",
        "video",
        "mute",
        "unmute",
        "muted",
        "keypad",
        "dialpad",
        "more",
        "options",
        "speaker",
        "notification center",
        "notifications",
        "control center",
        "control centre",
        "apple",
        "time sensitive",
        "now",
        "today",
        "yesterday"
    ]

    private static func isContinuityMetadataLabel(_ text: String) -> Bool {
        let lower = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if ignoredBannerLabels.contains(lower) {
            return true
        }
        return lower.hasPrefix("using your ip")
            || lower.hasPrefix("from your ip")
            || lower.hasPrefix("iphone cellular")
            || lower.hasPrefix("incoming ")
            || lower.hasPrefix("outgoing ")
            || lower.hasPrefix("facetime audio")
            || lower.hasPrefix("facetime video")
            || lower.hasPrefix("calling")
            || lower.hasPrefix("dialing")
            || lower.hasPrefix("connecting")
    }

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
                || text == "hang up" || text == "hangup" || text == "reject" || text == "leave"
                || text.contains("decline call") || text.contains("end call") || text.contains("leave call")
                || text.contains("send to voicemail") || text.contains("voicemail")
                || text.contains("phone.down")
                || text.hasPrefix("decline ") || text.hasPrefix("hang up ") || text.hasPrefix("end call")
                || text.contains("declinepopup") || text.contains("hanguppopup")
                || normalizedName.contains("name:decline") || normalizedName.contains("name:end")
                || normalizedName.contains("name:hang") || normalizedName.contains("name:reject")
                || normalizedName.contains("name:leave") {
                return .hangUp
            }

            if text == "mute" || text == "unmute" || text == "muted"
                || text.contains("mute call") || text.contains("mute audio") || text.contains("mute microphone")
                || text.contains("mic.slash") || text.contains("mic.fill")
                || normalizedName.contains("name:mute") || normalizedName.contains("name:unmute")
                || text.contains("mutebutton") {
                return .mute
            }

            if text == "video" || text == "facetime"
                || text.contains("switch to video") || text.contains("switch to facetime")
                || text.contains("facetime video") || text.contains("start video")
                || text.contains("video.fill") || text.contains("video.slash")
                || normalizedName.contains("name:video") || normalizedName.contains("name:facetime")
                || text.contains("videobutton") {
                return .video
            }

            if text == "keypad" || text == "dialpad" || text == "dial pad"
                || text.contains("show keypad") || text.contains("open keypad")
                || text.contains("circle.grid") || text.contains("dtmf")
                || normalizedName.contains("name:keypad") || text.contains("keypadbutton") {
                return .keypad
            }

            if text == "more" || text == "more options" || text == "call options"
                || text == "audio routes"
                || text.contains("ellipsis") || text.contains("morebutton")
                || normalizedName.contains("name:more") {
                return .more
            }
        }
        return nil
    }

    static func containsExplicitIncomingCallSignal(in rawTexts: [String]) -> Bool {
        let lowered = rawTexts.joined(separator: " ").lowercased()
        return lowered.contains("from your ip")
            || lowered.contains("iphone cellular call")
            || lowered.contains("incoming call")
            || lowered.contains("incoming audio call")
            || lowered.contains("incoming video call")
            || lowered.contains("facetime audio")
            || lowered.contains("facetime video")
    }

    static func containsActiveContinuitySignal(in rawTexts: [String]) -> Bool {
        if parseElapsedDuration(from: rawTexts) != nil {
            return true
        }
        let lowered = rawTexts.joined(separator: " ").lowercased()
        return lowered.contains("using your ip")
            || lowered.contains("calling")
            || lowered.contains("dialing")
            || lowered.contains("connecting")
            || lowered.contains("on hold")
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
        canMute: Bool = false,
        isMuted: Bool = false,
        canSwitchToVideo: Bool = false,
        canOpenKeypad: Bool = false,
        canOpenMore: Bool = false,
        sourceAppName: String = "Phone",
        now: Date = Date()
    ) -> CallInfo? {
        let hasActiveControl = canMute || canSwitchToVideo || canOpenKeypad || canOpenMore
        guard hasAnswerAction || hasHangUpAction else { return nil }

        // Expand VoiceOver / Continuity summary strings like
        // "Amma ❤️ or Amma❤️, Using Your iP..." or "Phone, Chintu 😍, From Your iPhone".
        var expandedTexts: [String] = []
        for raw in rawTexts {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if trimmed.contains(", ") {
                let parts = trimmed
                    .components(separatedBy: ", ")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                if parts.count > 1 && parts.contains(where: { isContinuityMetadataLabel($0) }) {
                    expandedTexts.append(contentsOf: parts)
                    continue
                }
            }
            expandedTexts.append(trimmed)
        }

        let cleanedTexts = expandedTexts.filter { !$0.isEmpty }
        let loweredJoined = cleanedTexts.joined(separator: " ").lowercased()
        let parsedDuration = parseElapsedDuration(from: cleanedTexts)
        let activeSignal = containsActiveContinuitySignal(in: cleanedTexts) || hasActiveControl

        let looksLikeCall = loweredJoined.contains("call")
            || loweredJoined.contains("facetime")
            || loweredJoined.contains("iphone")
            || loweredJoined.contains("using your ip")
            || loweredJoined.contains("from your ip")
            || loweredJoined.contains("ringing")
            || loweredJoined.contains("cellular")
            || (hasHangUpAction && parsedDuration != nil)
            || (hasAnswerAction && hasHangUpAction)

        guard looksLikeCall else { return nil }

        var phoneNumber: String?
        var callerName: String?
        var detectedState: String?
        var hasDialingWord = false

        for text in cleanedTexts {
            let lower = text.lowercased()

            if lower.contains("incoming") || lower.contains("ringing") {
                detectedState = String(localized: "Incoming Call")
            } else if lower.contains("calling") || lower.contains("dialing") || lower.contains("connecting") {
                hasDialingWord = true
                detectedState = String(localized: "Calling")
            } else if lower.hasPrefix("using your ip") {
                detectedState = String(localized: "Using iPhone")
            }

            if phoneNumber == nil, looksLikePhoneNumber(text) {
                phoneNumber = text
                continue
            }

            if !isContinuityMetadataLabel(text), callerName == nil {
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

        let isIncoming = hasAnswerAction && !activeSignal
        let isWaitingDial = hasDialingWord && parsedDuration == nil && !hasActiveControl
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
            canAnswer: isIncoming && hasAnswerAction,
            canHangUp: hasHangUpAction,
            canMute: !isIncoming && canMute,
            isMuted: isMuted,
            canSwitchToVideo: !isIncoming && canSwitchToVideo,
            canOpenKeypad: !isIncoming && canOpenKeypad,
            canOpenMore: !isIncoming && canOpenMore,
            connectedAt: connectedAt
        )
    }
}

/// Strictly on-device, in-memory resolver that enriches active calls with
/// contact display name, formatted number, and thumbnail ONLY when the user has
/// already authorized Contacts access. Never persists or transmits contact data.
private final class LocalCallContactResolver {
    struct Entry {
        let fullName: String?
        let phoneNumber: String?
        let thumbnailData: Data?
    }

    private let store = CNContactStore()
    private let lock = NSLock()
    private var cache: [String: Entry?] = [:]
    private var observer: NSObjectProtocol?

    init() {
        observer = NotificationCenter.default.addObserver(
            forName: .CNContactStoreDidChange,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            guard let self else { return }
            self.lock.lock()
            self.cache.removeAll()
            self.lock.unlock()
        }
    }

    deinit {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func enrich(_ info: CallInfo) -> CallInfo {
        guard CNContactStore.authorizationStatus(for: .contacts) == .authorized else {
            return info
        }
        guard !info.isPreview else { return info }
        guard info.phoneNumber == nil || info.contactThumbnailData == nil || CallMonitorParser.looksLikePhoneNumber(info.callerName) else {
            return info
        }

        let key = "\(info.callerName.lowercased())|\(info.phoneNumber ?? "")"
        lock.lock()
        let cachedHit = cache[key]
        lock.unlock()
        if let cached = cachedHit {
            return apply(cached, to: info)
        }

        let resolved = lookup(name: info.callerName, phone: info.phoneNumber)
        lock.lock()
        if cache.count > 64 {
            cache.removeAll()
        }
        cache[key] = resolved
        lock.unlock()
        return apply(resolved, to: info)
    }

    private func apply(_ entry: Entry?, to info: CallInfo) -> CallInfo {
        guard let entry else { return info }
        let updatedName: String? = CallMonitorParser.looksLikePhoneNumber(info.callerName) ? entry.fullName : nil
        let updatedPhone: String? = (info.phoneNumber == nil) ? entry.phoneNumber : nil
        return info.withContactEnrichment(
            callerName: updatedName,
            phoneNumber: updatedPhone,
            thumbnailData: entry.thumbnailData
        )
    }

    private func lookup(name: String, phone: String?) -> Entry? {
        let keys: [CNKeyDescriptor] = [
            CNContactGivenNameKey as CNKeyDescriptor,
            CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactNicknameKey as CNKeyDescriptor,
            CNContactOrganizationNameKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactThumbnailImageDataKey as CNKeyDescriptor
        ]

        if let phone, !phone.isEmpty {
            let predicate = CNContact.predicateForContacts(matching: CNPhoneNumber(stringValue: phone))
            if let contacts = try? store.unifiedContacts(matching: predicate, keysToFetch: keys),
               let first = contacts.first {
                return entry(from: first)
            }
        }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !CallMonitorParser.looksLikePhoneNumber(trimmedName) else {
            return nil
        }

        // Apple formats dual-name suggestions like "Amma ❤️ or Amma❤️"; split cleanly for lookup.
        let searchCandidates = trimmedName
            .components(separatedBy: " or ")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        for candidate in searchCandidates {
            let predicate = CNContact.predicateForContacts(matchingName: candidate)
            if let contacts = try? store.unifiedContacts(matching: predicate, keysToFetch: keys),
               let first = contacts.first {
                return entry(from: first)
            }
        }
        return nil
    }

    private func entry(from contact: CNContact) -> Entry {
        let full = [contact.givenName, contact.familyName]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        let displayName = !full.isEmpty
            ? full
            : (!contact.nickname.isEmpty ? contact.nickname : contact.organizationName)
        let primaryPhone = contact.phoneNumbers.first?.value.stringValue
        return Entry(
            fullName: displayName.isEmpty ? nil : displayName,
            phoneNumber: primaryPhone,
            thumbnailData: contact.thumbnailImageData
        )
    }
}

/// Inspects local macOS call notifications / FaceTime / Phone UI strictly in volatile memory
/// off the main thread. Never writes call metadata, phone numbers, or history to disk and
/// never transmits any call details off-device.
@MainActor
final class CallMonitorManager: ObservableObject {
    static let shared = CallMonitorManager()

    @Published private(set) var activeCall: CallInfo?
    @Published private(set) var hasAccessibilityPermission: Bool = AXIsProcessTrusted()
    @Published private(set) var didHideAppleCallBanner: Bool = false

    private struct AXActionTarget: @unchecked Sendable {
        let element: AXUIElement
        let action: CFString
    }

    private struct InspectedCall: @unchecked Sendable {
        let info: CallInfo
        let answerTarget: AXActionTarget?
        let hangUpTarget: AXActionTarget?
        let fallbackHangUpTargets: [AXActionTarget]
        let muteTarget: AXActionTarget?
        let videoTarget: AXActionTarget?
        let keypadTarget: AXActionTarget?
        let moreTarget: AXActionTarget?
        let windowElement: AXUIElement?
        let ownerPID: pid_t
        let ownerBundleID: String
    }

    private struct ParkedWindowState {
        let window: AXUIElement
        let pid: pid_t
        let originalPosition: CGPoint?
        let wasAppHidden: Bool
    }

    // All AXUIElement queries & actions run exclusively on `axQueue` so the main UI thread never blocks.
    private let axQueue = DispatchQueue(label: "com.balavardhanthota.spandix.callmonitor.ax", qos: .userInitiated)
    private let contactResolver = LocalCallContactResolver()

    private var answerTarget: AXActionTarget?
    private var hangUpTarget: AXActionTarget?
    private var fallbackHangUpTargets: [AXActionTarget] = []
    private var muteTarget: AXActionTarget?
    private var videoTarget: AXActionTarget?
    private var keypadTarget: AXActionTarget?
    private var moreTarget: AXActionTarget?

    private var parkedWindow: ParkedWindowState?
    private var isRefreshInFlight = false
    private var suppressedReappearUntil: Date = .distantPast

    private var pollTimer: Timer?
    private var previewDismissTask: Task<Void, Never>?
    private var enabledObserver: AnyCancellable?
    private var bannerModeObserver: AnyCancellable?
    private var accessibilityObserver: AnyCancellable?
    private var activeCallStartedAt: Date?
    private var lastCallerIdentity: (name: String, phone: String?)?

    private static let activePollInterval: TimeInterval = 0.65
    private static let idlePollInterval: TimeInterval = 2.0
    private static let axTimeout: Float = 0.3
    private var currentPollInterval: TimeInterval = idlePollInterval

    private init() {
        guard !AppRuntimeEnvironment.isRunningTests else { return }

        enabledObserver = Defaults.publisher(.enableCallLiveActivity, options: [.initial])
            .receive(on: DispatchQueue.main)
            .sink { [weak self] change in
                if change.newValue {
                    self?.startMonitoring()
                } else {
                    self?.stopMonitoring()
                }
            }

        bannerModeObserver = Defaults.publisher(.callBannerDisplayMode, options: [])
            .receive(on: DispatchQueue.main)
            .sink { [weak self] change in
                guard let self else { return }
                if change.newValue == .appleAndSpandix {
                    self.restoreParkedWindowIfNeeded()
                }
                if Defaults[.enableCallLiveActivity] {
                    self.refreshCallState()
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
        restoreParkedWindowIfNeeded()
        clearInMemoryCallState()
    }

    func triggerTestPreview() {
        previewDismissTask?.cancel()
        clearActionTargets()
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

    func triggerActiveCallPreview() {
        previewDismissTask?.cancel()
        clearActionTargets()
        let connectedTime = Date()
        activeCallStartedAt = connectedTime
        activeCall = CallInfo(
            callerName: String(localized: "Preview Caller"),
            phoneNumber: "+1 (555) 014-8920",
            stateLabel: String(localized: "Using iPhone (Preview)"),
            isIncoming: false,
            sourceAppName: "Phone",
            canAnswer: false,
            canHangUp: true,
            canMute: true,
            isMuted: false,
            canSwitchToVideo: true,
            canOpenKeypad: true,
            canOpenMore: true,
            connectedAt: connectedTime,
            isPreview: true
        )
        previewDismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(12))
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
            triggerActiveCallPreview()
            return
        }

        guard let target = answerTarget else { return }
        activeCallStartedAt = Date()
        axQueue.async { [weak self] in
            _ = AXUIElementPerformAction(target.element, target.action)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                self?.refreshCallState()
            }
        }
    }

    func toggleMute() {
        if let current = activeCall, current.isPreview {
            activeCall = CallInfo(
                callerName: current.callerName,
                phoneNumber: current.phoneNumber,
                stateLabel: current.stateLabel,
                isIncoming: current.isIncoming,
                sourceAppName: current.sourceAppName,
                canAnswer: current.canAnswer,
                canHangUp: current.canHangUp,
                canMute: current.canMute,
                isMuted: !current.isMuted,
                canSwitchToVideo: current.canSwitchToVideo,
                canOpenKeypad: current.canOpenKeypad,
                canOpenMore: current.canOpenMore,
                connectedAt: current.connectedAt,
                isPreview: true,
                contactThumbnailData: current.contactThumbnailData
            )
            return
        }

        guard let target = muteTarget else { return }
        if let current = activeCall {
            activeCall = CallInfo(
                callerName: current.callerName,
                phoneNumber: current.phoneNumber,
                stateLabel: current.stateLabel,
                isIncoming: current.isIncoming,
                sourceAppName: current.sourceAppName,
                canAnswer: current.canAnswer,
                canHangUp: current.canHangUp,
                canMute: current.canMute,
                isMuted: !current.isMuted,
                canSwitchToVideo: current.canSwitchToVideo,
                canOpenKeypad: current.canOpenKeypad,
                canOpenMore: current.canOpenMore,
                connectedAt: current.connectedAt,
                isPreview: false,
                contactThumbnailData: current.contactThumbnailData
            )
        }
        axQueue.async { [weak self] in
            _ = AXUIElementPerformAction(target.element, target.action)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                self?.refreshCallState()
            }
        }
    }

    func toggleFaceTimeVideo() {
        if activeCall?.isPreview == true { return }
        guard let target = videoTarget else { return }
        axQueue.async { [weak self] in
            _ = AXUIElementPerformAction(target.element, target.action)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                self?.refreshCallState()
            }
        }
    }

    func openKeypad() {
        if activeCall?.isPreview == true { return }
        guard let target = keypadTarget else { return }
        restoreParkedWindowIfNeeded()
        axQueue.async {
            _ = AXUIElementPerformAction(target.element, target.action)
        }
    }

    func openMoreOptions() {
        if activeCall?.isPreview == true { return }
        guard let target = moreTarget else { return }
        axQueue.async {
            _ = AXUIElementPerformAction(target.element, target.action)
        }
    }

    func hangUpCall() {
        if activeCall?.isPreview == true {
            dismissPreview()
            return
        }

        let primary = hangUpTarget
        let fallbacks = fallbackHangUpTargets
        suppressedReappearUntil = Date().addingTimeInterval(2.5)
        restoreParkedWindowIfNeeded()
        clearInMemoryCallState()

        axQueue.async { [weak self] in
            var performed = false
            if let primary {
                if AXUIElementPerformAction(primary.element, primary.action) == .success {
                    performed = true
                }
            }
            if !performed {
                for fallback in fallbacks {
                    if AXUIElementPerformAction(fallback.element, fallback.action) == .success {
                        break
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                self?.refreshCallState()
            }
        }
    }

    private func clearActionTargets() {
        answerTarget = nil
        hangUpTarget = nil
        fallbackHangUpTargets = []
        muteTarget = nil
        videoTarget = nil
        keypadTarget = nil
        moreTarget = nil
    }

    private func clearInMemoryCallState() {
        clearActionTargets()
        activeCallStartedAt = nil
        lastCallerIdentity = nil
        if didHideAppleCallBanner {
            didHideAppleCallBanner = false
        }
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
            restoreParkedWindowIfNeeded()
            clearInMemoryCallState()
            return
        }

        if Date() < suppressedReappearUntil {
            return
        }

        guard !isRefreshInFlight else { return }
        isRefreshInFlight = true

        let hadActiveCall = activeCall != nil
        let targetAppSnapshots = buildTargetAppSnapshots()
        let bannerMode = Defaults[.callBannerDisplayMode]
        let offscreenPoint = offscreenParkPoint()

        axQueue.async { [weak self] in
            guard let self else { return }
            let detected = self.scanForActiveCall(
                targetApps: targetAppSnapshots,
                hadActiveCall: hadActiveCall
            )
            let enrichedDetected = detected.map { call in
                InspectedCall(
                    info: self.contactResolver.enrich(call.info),
                    answerTarget: call.answerTarget,
                    hangUpTarget: call.hangUpTarget,
                    fallbackHangUpTargets: call.fallbackHangUpTargets,
                    muteTarget: call.muteTarget,
                    videoTarget: call.videoTarget,
                    keypadTarget: call.keypadTarget,
                    moreTarget: call.moreTarget,
                    windowElement: call.windowElement,
                    ownerPID: call.ownerPID,
                    ownerBundleID: call.ownerBundleID
                )
            }

            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.isRefreshInFlight = false
                if let detectedCall = enrichedDetected, Date() >= self.suppressedReappearUntil {
                    self.applyDetectedCall(
                        detectedCall,
                        bannerMode: bannerMode,
                        offscreenPoint: offscreenPoint
                    )
                } else {
                    self.restoreParkedWindowIfNeeded()
                    self.clearInMemoryCallState()
                    if self.currentPollInterval != Self.idlePollInterval {
                        self.schedulePollTimer(interval: Self.idlePollInterval)
                    }
                }
            }
        }
    }

    private struct TargetAppSnapshot: @unchecked Sendable {
        let pid: pid_t
        let bundleID: String
        let label: String
        let includeMenuBar: Bool
    }

    private func buildTargetAppSnapshots() -> (targets: [TargetAppSnapshot], hasPhoneOrFaceTimeRunning: Bool) {
        let definitions: [(bundleID: String, label: String, includeMenuBar: Bool)] = [
            ("com.apple.notificationcenterui", "Phone", false),
            ("com.apple.UserNotificationCenter", "Phone", false),
            ("com.apple.FaceTime.FaceTimeNotificationExtension", "Phone", false),
            ("com.apple.mobilephone", "Phone", false),
            ("com.apple.Phone", "Phone", false),
            ("com.apple.InCallService", "Phone", false),
            ("com.apple.FaceTime", "FaceTime", false)
        ]

        var snapshots: [TargetAppSnapshot] = []
        var hasPhoneOrFaceTimeRunning = false

        for def in definitions {
            let apps = NSRunningApplication.runningApplications(withBundleIdentifier: def.bundleID)
            for app in apps {
                snapshots.append(TargetAppSnapshot(
                    pid: app.processIdentifier,
                    bundleID: def.bundleID,
                    label: def.label,
                    includeMenuBar: def.includeMenuBar
                ))
                if def.bundleID == "com.apple.FaceTime"
                    || def.bundleID == "com.apple.Phone"
                    || def.bundleID == "com.apple.mobilephone"
                    || def.bundleID == "com.apple.InCallService" {
                    hasPhoneOrFaceTimeRunning = true
                }
            }
        }
        return (snapshots, hasPhoneOrFaceTimeRunning)
    }

    private func applyDetectedCall(
        _ detected: InspectedCall,
        bannerMode: CallBannerDisplayMode,
        offscreenPoint: CGPoint
    ) {
        answerTarget = detected.answerTarget
        hangUpTarget = detected.hangUpTarget
        fallbackHangUpTargets = detected.fallbackHangUpTargets
        muteTarget = detected.muteTarget
        videoTarget = detected.videoTarget
        keypadTarget = detected.keypadTarget
        moreTarget = detected.moreTarget

        let info = stabilizedCallInfo(from: detected.info)
        if activeCall != info {
            activeCall = info
        }
        if currentPollInterval != Self.activePollInterval {
            schedulePollTimer(interval: Self.activePollInterval)
        }

        if bannerMode == .spandixOnly {
            hideAppleBannerIfPermitted(for: detected, offscreenPoint: offscreenPoint)
        } else {
            restoreParkedWindowIfNeeded()
        }
    }

    private func offscreenParkPoint() -> CGPoint {
        let maxX = NSScreen.screens.map { $0.frame.maxX }.max() ?? 3000
        return CGPoint(x: maxX + 120, y: 40)
    }

    private func hideAppleBannerIfPermitted(for detected: InspectedCall, offscreenPoint: CGPoint) {
        guard let window = detected.windowElement else {
            didHideAppleCallBanner = false
            return
        }

        if let currentParked = parkedWindow, CFEqual(currentParked.window, window) {
            didHideAppleCallBanner = currentParked.originalPosition != nil || currentParked.wasAppHidden
            return
        }

        restoreParkedWindowIfNeeded()

        let ownerBundle = detected.ownerBundleID
        let ownerPID = detected.ownerPID
        axQueue.async { [weak self] in
            guard let self else { return }
            var isSettable: DarwinBoolean = false
            let canSetPosition = AXUIElementIsAttributeSettable(window, kAXPositionAttribute as CFString, &isSettable) == .success
                && isSettable.boolValue

            var originalPoint: CGPoint?
            var hiddenByApp = false

            if canSetPosition {
                var posValue: CFTypeRef?
                if AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &posValue) == .success,
                   let rawVal = posValue,
                   CFGetTypeID(rawVal) == AXValueGetTypeID() {
                    let axVal = unsafeBitCast(rawVal, to: AXValue.self)
                    var currentPoint = CGPoint.zero
                    if AXValueGetValue(axVal, .cgPoint, &currentPoint) {
                        originalPoint = currentPoint
                    }
                }
                var target = offscreenPoint
                if let newPosValue = AXValueCreate(.cgPoint, &target) {
                    _ = AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, newPosValue)
                }
            } else if ownerBundle == "com.apple.mobilephone" || ownerBundle == "com.apple.FaceTime" {
                hiddenByApp = true
                DispatchQueue.main.async {
                    _ = NSRunningApplication(processIdentifier: ownerPID)?.hide()
                }
            }

            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if originalPoint != nil || hiddenByApp {
                    self.parkedWindow = ParkedWindowState(
                        window: window,
                        pid: ownerPID,
                        originalPosition: originalPoint,
                        wasAppHidden: hiddenByApp
                    )
                    self.didHideAppleCallBanner = true
                } else {
                    self.didHideAppleCallBanner = false
                }
            }
        }
    }

    private func restoreParkedWindowIfNeeded() {
        guard let parked = parkedWindow else {
            didHideAppleCallBanner = false
            return
        }
        parkedWindow = nil
        didHideAppleCallBanner = false

        if parked.wasAppHidden {
            _ = NSRunningApplication(processIdentifier: parked.pid)?.unhide()
        }

        if let original = parked.originalPosition {
            axQueue.async {
                var point = original
                if let posValue = AXValueCreate(.cgPoint, &point) {
                    _ = AXUIElementSetAttributeValue(parked.window, kAXPositionAttribute as CFString, posValue)
                }
            }
        }
    }

    nonisolated private func scanForActiveCall(
        targetApps: (targets: [TargetAppSnapshot], hasPhoneOrFaceTimeRunning: Bool),
        hadActiveCall: Bool
    ) -> InspectedCall? {
        let onScreenCandidates = discoverOnScreenCallWindowProcesses()
        guard hadActiveCall || targetApps.hasPhoneOrFaceTimeRunning || !onScreenCandidates.isEmpty else {
            return nil
        }

        var inspectedPIDs: Set<pid_t> = []

        for target in targetApps.targets {
            inspectedPIDs.insert(target.pid)
            if let detected = inspectProcess(
                pid: target.pid,
                bundleID: target.bundleID,
                sourceAppName: target.label,
                includeMenuBar: target.includeMenuBar
            ) {
                return detected
            }
        }

        for candidate in onScreenCandidates where !inspectedPIDs.contains(candidate.pid) {
            if let detected = inspectProcess(
                pid: candidate.pid,
                bundleID: candidate.bundleID,
                sourceAppName: candidate.label,
                includeMenuBar: false
            ) {
                return detected
            }
        }

        return nil
    }

    nonisolated private func discoverOnScreenCallWindowProcesses() -> [(pid: pid_t, bundleID: String, label: String)] {
        guard let windowList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        var matches: [(pid: pid_t, bundleID: String, label: String)] = []
        var seen: Set<pid_t> = []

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
                let bid = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? ownerName
                matches.append((pid: pid, bundleID: bid, label: label))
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
                // Only re-anchor if OS elapsed time differs materially (> 2.5s), otherwise avoid timer jitter.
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
            canMute: detected.canMute,
            isMuted: detected.isMuted,
            canSwitchToVideo: detected.canSwitchToVideo,
            canOpenKeypad: detected.canOpenKeypad,
            canOpenMore: detected.canOpenMore,
            connectedAt: activeCallStartedAt,
            isPreview: detected.isPreview,
            contactThumbnailData: detected.contactThumbnailData
        )
    }

    nonisolated private func inspectProcess(
        pid: pid_t,
        bundleID: String,
        sourceAppName: String,
        includeMenuBar: Bool
    ) -> InspectedCall? {
        let appElement = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(appElement, Self.axTimeout)

        let windows: [AXUIElement] = copyAXAttribute(kAXWindowsAttribute as CFString, from: appElement) ?? []
        var roots: [(element: AXUIElement, window: AXUIElement?)] = windows.map { ($0, $0) }
        if let appChildren: [AXUIElement] = copyAXAttribute(kAXChildrenAttribute as CFString, from: appElement) {
            for child in appChildren {
                let role: String = copyAXAttribute(kAXRoleAttribute as CFString, from: child) ?? ""
                if role == (kAXMenuBarRole as String) || role == (kAXMenuBarItemRole as String) {
                    continue
                }
                if windows.contains(where: { CFEqual($0, child) }) {
                    continue
                }
                roots.append((child, windows.first))
            }
        }

        for rootEntry in roots {
            let bannerContainers = findBannerContainers(under: rootEntry.element, maxNodes: 1600)
            for container in bannerContainers {
                if let inspected = evaluateContainerTree(
                    container,
                    windowElement: rootEntry.window,
                    ownerPID: pid,
                    ownerBundleID: bundleID,
                    sourceAppName: sourceAppName,
                    maxNodes: 800
                ) {
                    return inspected
                }
            }
            if let inspected = evaluateContainerTree(
                rootEntry.element,
                windowElement: rootEntry.window,
                ownerPID: pid,
                ownerBundleID: bundleID,
                sourceAppName: sourceAppName,
                maxNodes: 1500
            ) {
                return inspected
            }
        }
        return nil
    }

    nonisolated private func findBannerContainers(under root: AXUIElement, maxNodes: Int) -> [AXUIElement] {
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

    nonisolated private func evaluateContainerTree(
        _ root: AXUIElement,
        windowElement: AXUIElement?,
        ownerPID: pid_t,
        ownerBundleID: String,
        sourceAppName: String,
        maxNodes: Int
    ) -> InspectedCall? {
        var queue: [AXUIElement] = [root]
        var cursor = 0

        var leafTexts: [String] = []
        var fallbackContainerTexts: [String] = []
        var answerTarget: AXActionTarget?
        var hangUpTarget: AXActionTarget?
        var fallbackHangUpTargets: [AXActionTarget] = []
        var muteTarget: AXActionTarget?
        var isMuted = false
        var videoTarget: AXActionTarget?
        var keypadTarget: AXActionTarget?
        var moreTarget: AXActionTarget?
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
                || role == (kAXCheckBoxRole as String)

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
                    let target = AXActionTarget(element: element, action: kAXPressAction as CFString)
                    if hangUpTarget == nil {
                        hangUpTarget = target
                    } else {
                        fallbackHangUpTargets.append(target)
                    }
                case .mute:
                    if muteTarget == nil {
                        muteTarget = AXActionTarget(element: element, action: kAXPressAction as CFString)
                    }
                    let numVal: NSNumber? = copyAXAttribute(kAXValueAttribute as CFString, from: element)
                    let mutedText = ([title, desc, help] + childLabels)
                        .compactMap { $0?.lowercased() }
                        .joined(separator: " ")
                    if numVal?.intValue == 1 || mutedText.contains("unmute") || mutedText.contains("muted") {
                        isMuted = true
                    }
                case .video:
                    if videoTarget == nil {
                        videoTarget = AXActionTarget(element: element, action: kAXPressAction as CFString)
                    }
                case .keypad:
                    if keypadTarget == nil {
                        keypadTarget = AXActionTarget(element: element, action: kAXPressAction as CFString)
                    }
                case .more:
                    if moreTarget == nil {
                        moreTarget = AXActionTarget(element: element, action: kAXPressAction as CFString)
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
                            let target = AXActionTarget(element: element, action: actionName as CFString)
                            if hangUpTarget == nil {
                                hangUpTarget = target
                            } else {
                                fallbackHangUpTargets.append(target)
                            }
                        case .mute, .video, .keypad, .more, nil:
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
        let hasActiveContinuityText = CallMonitorParser.containsActiveContinuitySignal(in: orderedTexts)
        let hasIncomingContinuityText = CallMonitorParser.containsExplicitIncomingCallSignal(in: orderedTexts)

        // Active / Outgoing Continuity call fallback ("Using Your iPhone..."):
        // Strictly gated on explicit active Continuity call text so non-call system UIs
        // containing a "Video" or "More" button never synthesize a false call.
        if hasActiveContinuityText {
            answerTarget = nil
            if hangUpTarget == nil, let rightmost = unmatchedActionButtons.last {
                hangUpTarget = AXActionTarget(element: rightmost.element, action: rightmost.action)
                fallbackHangUpTargets.append(contentsOf: unmatchedActionButtons.reversed().dropFirst().prefix(1).map {
                    AXActionTarget(element: $0.element, action: $0.action)
                })
            }
            if videoTarget == nil, muteTarget == nil, keypadTarget == nil, moreTarget == nil, unmatchedActionButtons.count >= 5 {
                videoTarget = AXActionTarget(element: unmatchedActionButtons[0].element, action: unmatchedActionButtons[0].action)
                muteTarget = AXActionTarget(element: unmatchedActionButtons[1].element, action: unmatchedActionButtons[1].action)
                keypadTarget = AXActionTarget(element: unmatchedActionButtons[2].element, action: unmatchedActionButtons[2].action)
                moreTarget = AXActionTarget(element: unmatchedActionButtons[3].element, action: unmatchedActionButtons[3].action)
            }
        } else if hasIncomingContinuityText {
            // Incoming ringing Continuity banner fallback (green phone + red split decline pill):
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
            canMute: muteTarget != nil,
            isMuted: isMuted,
            canSwitchToVideo: videoTarget != nil,
            canOpenKeypad: keypadTarget != nil,
            canOpenMore: moreTarget != nil || keypadTarget != nil,
            sourceAppName: sourceAppName
        ) else {
            return nil
        }

        return InspectedCall(
            info: info,
            answerTarget: answerTarget,
            hangUpTarget: hangUpTarget,
            fallbackHangUpTargets: fallbackHangUpTargets,
            muteTarget: muteTarget,
            videoTarget: videoTarget,
            keypadTarget: keypadTarget,
            moreTarget: moreTarget,
            windowElement: windowElement,
            ownerPID: ownerPID,
            ownerBundleID: ownerBundleID
        )
    }

    nonisolated private func childImageOrTextLabels(from children: [AXUIElement]) -> [String] {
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

    nonisolated private func copyActionNames(from element: AXUIElement) -> [String]? {
        var names: CFArray?
        let status = AXUIElementCopyActionNames(element, &names)
        guard status == .success else { return nil }
        return names as? [String]
    }

    nonisolated private func copyAXAttribute<T>(_ attribute: CFString, from element: AXUIElement) -> T? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard status == .success else { return nil }
        return value as? T
    }
}
