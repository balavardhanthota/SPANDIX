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
import Contacts
import Defaults
import Foundation
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Home Hub Local Data Models

enum SpandixHomeHubMode: String, CaseIterable, Codable, Defaults.Serializable, Identifiable {
    case calendar
    case meetings
    case notes
    case tasks
    case apps
    case photos
    case shortcuts
    case contacts
    case dropZone

    var id: String { rawValue }

    var label: String {
        switch self {
        case .calendar: return "Calendar"
        case .meetings: return "Meetings"
        case .notes: return "Notes"
        case .tasks: return "Tasks"
        case .apps: return "Apps"
        case .photos: return "Photos"
        case .shortcuts: return "Shortcuts"
        case .contacts: return "Contacts"
        case .dropZone: return "Links & Drop"
        }
    }

    var systemImage: String {
        switch self {
        case .calendar: return "calendar"
        case .meetings: return "video.badge.checkmark"
        case .notes: return "note.text"
        case .tasks: return "checklist"
        case .apps: return "square.grid.2x2.fill"
        case .photos: return "photo.on.rectangle.angled"
        case .shortcuts: return "bolt.circle.fill"
        case .contacts: return "person.2.fill"
        case .dropZone: return "link.badge.plus"
        }
    }
}

struct SpandixQuickNote: Codable, Hashable, Identifiable, Defaults.Serializable {
    var id: UUID = UUID()
    var title: String
    var body: String
    var isPinned: Bool = false
    var updatedAt: Date = Date()
}

struct SpandixQuickTask: Codable, Hashable, Identifiable, Defaults.Serializable {
    var id: UUID = UUID()
    var title: String
    var isCompleted: Bool = false
    var createdAt: Date = Date()
}

struct SpandixPinnedApp: Codable, Hashable, Identifiable, Defaults.Serializable {
    var id: UUID = UUID()
    var name: String
    var bundleIdentifier: String
    var path: String

    static var defaultStarterApps: [SpandixPinnedApp] {
        let candidates: [(String, String, String)] = [
            ("Safari", "com.apple.Safari", "/Applications/Safari.app"),
            ("Music", "com.apple.Music", "/System/Applications/Music.app"),
            ("Messages", "com.apple.MobileSMS", "/System/Applications/Messages.app"),
            ("Finder", "com.apple.finder", "/System/Library/CoreServices/Finder.app")
        ]
        return candidates.compactMap { name, bundleID, path in
            guard FileManager.default.fileExists(atPath: path) else { return nil }
            return SpandixPinnedApp(name: name, bundleIdentifier: bundleID, path: path)
        }
    }
}

struct SpandixFavoriteContact: Codable, Hashable, Identifiable, Defaults.Serializable {
    var id: UUID = UUID()
    var name: String
    var handle: String
    var relationLabel: String

    init(id: UUID = UUID(), name: String, handle: String, relationLabel: String = "") {
        self.id = id
        self.name = name
        self.handle = handle
        self.relationLabel = relationLabel
    }

    var sanitizedHandle: String {
        handle
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
    }

    var initials: String {
        let parts = name
            .split(separator: " ")
            .prefix(2)
            .compactMap(\.first)
        if parts.isEmpty {
            return String(name.prefix(1)).uppercased()
        }
        return String(parts).uppercased()
    }

    func actionURL(for action: ContactQuickAction) -> URL? {
        let target = sanitizedHandle
        switch action {
        case .call:
            guard !target.isEmpty else { return nil }
            let allowed = CharacterSet(charactersIn: "+0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ@._-")
            let encoded = target.addingPercentEncoding(withAllowedCharacters: allowed) ?? target
            return URL(string: "tel:\(encoded)")
        case .faceTime:
            guard !target.isEmpty else { return nil }
            let encoded = target.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? target
            return URL(string: "facetime:\(encoded)")
        case .message:
            guard !target.isEmpty else { return nil }
            let encoded = target.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? target
            return URL(string: "sms:\(encoded)")
        case .findMy:
            return URL(string: "findmy://")
        }
    }
}

struct SpandixPinnedLink: Codable, Hashable, Identifiable, Defaults.Serializable {
    var id: UUID = UUID()
    var title: String
    var urlString: String
    var addedAt: Date = Date()

    var url: URL? {
        URL(string: urlString)
    }

    var displayHost: String {
        url?.host?.replacingOccurrences(of: "www.", with: "") ?? urlString
    }
}

enum ContactQuickAction {
    case call
    case faceTime
    case message
    case findMy
}

// MARK: - Meeting Schedule Helper

enum SpandixMeetingHelper {
    private static let linkRegex: NSRegularExpression? = try? NSRegularExpression(
        pattern: "https?://[^\\s<>\"'\\)]+",
        options: .caseInsensitive
    )

    static func extractMeetingURL(from event: EventModel) -> URL? {
        if let conference = event.conferenceURL {
            return conference
        }
        if let direct = event.url {
            return direct
        }
        for candidate in [event.location, event.notes] {
            guard let text = candidate, !text.isEmpty,
                  let regex = linkRegex else { continue }
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            let matches = regex.matches(in: text, range: range)
            for match in matches {
                guard let swiftRange = Range(match.range, in: text) else { continue }
                let raw = String(text[swiftRange])
                if isConferenceLink(raw), let url = URL(string: raw) {
                    return url
                }
            }
            if let first = matches.first,
               let swiftRange = Range(first.range, in: text),
               let url = URL(string: String(text[swiftRange])) {
                return url
            }
        }
        return nil
    }

    static func relativeScheduleLabel(start: Date, end: Date, now: Date = Date()) -> String {
        if start <= now && end > now {
            let minsLeft = max(1, Int(ceil(end.timeIntervalSince(now) / 60)))
            return "Now • \(minsLeft)m left"
        }
        let deltaMinutes = Int(round(start.timeIntervalSince(now) / 60))
        if deltaMinutes <= 0 {
            return "Ended"
        }
        if deltaMinutes < 60 {
            return "In \(deltaMinutes)m"
        }
        let hours = deltaMinutes / 60
        let remainder = deltaMinutes % 60
        return remainder == 0 ? "In \(hours)h" : "In \(hours)h \(remainder)m"
    }

    private static func isConferenceLink(_ urlString: String) -> Bool {
        let lower = urlString.lowercased()
        let hosts = ["zoom.us", "meet.google.com", "teams.microsoft.com", "webex.com", "facetime.apple.com"]
        return hosts.contains { lower.contains($0) }
    }
}

// MARK: - Local macOS Contacts Access Service (On-Device Only)

struct SpandixSystemContactItem: Identifiable, Hashable {
    let id: String
    let fullName: String
    let primaryHandle: String
    let label: String
}

@MainActor
final class SpandixMacContactsService: ObservableObject {
    static let shared = SpandixMacContactsService()

    @Published private(set) var authorizationStatus: CNAuthorizationStatus = CNContactStore.authorizationStatus(for: .contacts)
    @Published private(set) var systemContacts: [SpandixSystemContactItem] = []
    @Published private(set) var isLoading: Bool = false

    private let store = CNContactStore()

    private init() {}

    var isAuthorized: Bool {
        authorizationStatus == .authorized
    }

    func refreshAuthorizationAndLoadIfAuthorized() {
        authorizationStatus = CNContactStore.authorizationStatus(for: .contacts)
        if isAuthorized && systemContacts.isEmpty {
            loadLocalContacts()
        }
    }

    func requestContactsAccess() {
        store.requestAccess(for: .contacts) { [weak self] granted, _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.authorizationStatus = CNContactStore.authorizationStatus(for: .contacts)
                if granted {
                    self.loadLocalContacts()
                }
            }
        }
    }

    func loadLocalContacts() {
        guard CNContactStore.authorizationStatus(for: .contacts) == .authorized else { return }
        guard !isLoading else { return }
        isLoading = true

        Task.detached(priority: .userInitiated) { [store] in
            let keys: [CNKeyDescriptor] = [
                CNContactIdentifierKey as CNKeyDescriptor,
                CNContactGivenNameKey as CNKeyDescriptor,
                CNContactFamilyNameKey as CNKeyDescriptor,
                CNContactOrganizationNameKey as CNKeyDescriptor,
                CNContactPhoneNumbersKey as CNKeyDescriptor,
                CNContactEmailAddressesKey as CNKeyDescriptor
            ]
            var loaded: [SpandixSystemContactItem] = []
            let request = CNContactFetchRequest(keysToFetch: keys)
            request.sortOrder = .givenName

            try? store.enumerateContacts(with: request) { contact, _ in
                let fullName = [contact.givenName, contact.familyName]
                    .filter { !$0.isEmpty }
                    .joined(separator: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let resolvedName = fullName.isEmpty ? contact.organizationName : fullName
                guard !resolvedName.isEmpty else { return }

                let phone = contact.phoneNumbers.first?.value.stringValue
                let email = contact.emailAddresses.first.map { String($0.value) }
                guard let handle = (phone?.isEmpty == false ? phone : email), !handle.isEmpty else { return }

                let kindLabel = phone != nil ? "Phone" : "Email"
                loaded.append(
                    SpandixSystemContactItem(
                        id: contact.identifier,
                        fullName: resolvedName,
                        primaryHandle: handle,
                        label: kindLabel
                    )
                )
            }

            await MainActor.run {
                self.systemContacts = loaded
                self.isLoading = false
            }
        }
    }
}

// MARK: - Local Media & Shortcuts Helpers

enum SpandixHomeHubActions {
    private static let allowedImageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "heic", "webp", "gif", "tiff"
    ]

    static func appEntry(from url: URL) -> SpandixPinnedApp? {
        guard url.pathExtension.lowercased() == "app" else { return nil }
        let bundle = Bundle(url: url)
        let bundleID = bundle?.bundleIdentifier ?? ""
        let displayName = (bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? url.deletingPathExtension().lastPathComponent
        return SpandixPinnedApp(name: displayName, bundleIdentifier: bundleID, path: url.path)
    }

    static func launchApp(_ entry: SpandixPinnedApp) {
        let appURL = URL(fileURLWithPath: entry.path)
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        if FileManager.default.fileExists(atPath: appURL.path) {
            NSWorkspace.shared.openApplication(at: appURL, configuration: config)
        } else if !entry.bundleIdentifier.isEmpty,
                  let resolvedURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: entry.bundleIdentifier) {
            NSWorkspace.shared.openApplication(at: resolvedURL, configuration: config)
        }
    }

    static func localPhotosDirectory() -> URL? {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let dir = appSupport.appendingPathComponent("SPANDIX/HomePhotos", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func importLocalPhoto(from sourceURL: URL) -> String? {
        let ext = sourceURL.pathExtension.lowercased()
        guard allowedImageExtensions.contains(ext),
              let dir = localPhotosDirectory() else {
            return nil
        }
        let destination = dir.appendingPathComponent("\(UUID().uuidString).\(ext)")
        do {
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: sourceURL, to: destination)
            return destination.path
        } catch {
            return sourceURL.path
        }
    }

    static func importLocalImageData(_ data: Data) -> String? {
        guard let dir = localPhotosDirectory(),
              NSImage(data: data) != nil else {
            return nil
        }
        let destination = dir.appendingPathComponent("\(UUID().uuidString).png")
        do {
            try data.write(to: destination, options: .atomic)
            return destination.path
        } catch {
            return nil
        }
    }

    static func listInstalledShortcuts() async -> [String] {
        await Task.detached(priority: .utility) {
            let executable = "/usr/bin/shortcuts"
            guard FileManager.default.isExecutableFile(atPath: executable) else { return [] }
            let process = Process()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = ["list"]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            do {
                try process.run()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                guard process.terminationStatus == 0,
                      let output = String(data: data, encoding: .utf8) else {
                    return []
                }
                return output
                    .components(separatedBy: .newlines)
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
            } catch {
                return []
            }
        }.value
    }

    static func runShortcut(named name: String) async -> Bool {
        await Task.detached(priority: .userInitiated) {
            let executable = "/usr/bin/shortcuts"
            guard FileManager.default.isExecutableFile(atPath: executable) else { return false }
            let process = Process()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = ["run", name]
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            do {
                try process.run()
                process.waitUntilExit()
                return process.terminationStatus == 0
            } catch {
                return false
            }
        }.value
    }
}

// MARK: - Home Workspace Hub View

struct SpandixHomeHubView<CalendarContent: View>: View {
    @EnvironmentObject private var vm: DynamicIslandViewModel
    @ObservedObject private var calendarManager = CalendarManager.shared
    @ObservedObject private var contactsService = SpandixMacContactsService.shared
    @Default(.homeHubMode) private var homeHubMode
    @Default(.homePinnedApps) private var pinnedApps
    @Default(.homePinnedPhotoPaths) private var pinnedPhotoPaths
    @Default(.homePinnedShortcuts) private var pinnedShortcuts
    @Default(.homeFavoriteContacts) private var favoriteContacts
    @Default(.homePinnedLinks) private var pinnedLinks
    @Default(.homeQuickNotes) private var quickNotes
    @Default(.homeQuickTasks) private var quickTasks
    @Default(.showCalendar) private var showCalendar
    @Default(.showHomeWidgetCalendar) private var showWidgetCalendar
    @Default(.showHomeWidgetMeetings) private var showWidgetMeetings
    @Default(.showHomeWidgetNotes) private var showWidgetNotes
    @Default(.showHomeWidgetTasks) private var showWidgetTasks
    @Default(.showHomeWidgetApps) private var showWidgetApps
    @Default(.showHomeWidgetPhotos) private var showWidgetPhotos
    @Default(.showHomeWidgetShortcuts) private var showWidgetShortcuts
    @Default(.showHomeWidgetContacts) private var showWidgetContacts
    @Default(.showHomeWidgetLinksDrop) private var showWidgetLinksDrop

    @ViewBuilder let calendarContent: () -> CalendarContent

    @State private var selectedPhotoIndex: Int = 0
    @State private var availableShortcuts: [String] = []
    @State private var runningShortcutName: String?
    @State private var lastCompletedShortcutName: String?
    @State private var showAddContactSheet = false
    @State private var showMacContactsPicker = false
    @State private var macContactSearchText = ""
    @State private var showShortcutPickerPopover = false
    @State private var showNewMeetingPopover = false
    @State private var meetingTitle = ""
    @State private var meetingStartDate = Date().addingTimeInterval(3600)
    @State private var meetingDurationMinutes = 30
    @State private var meetingLink = ""
    @State private var meetingSelectedCalendarID = ""
    @State private var meetingSaveError: String?
    @State private var isSavingMeeting = false
    @State private var showNewNotePopover = false
    @State private var newNoteTitle = ""
    @State private var newNoteBody = ""
    @State private var copiedNoteID: UUID?
    @State private var newTaskTitle = ""
    @State private var showNewTaskPopover = false
    @State private var popoverTaskTitle = ""
    @State private var newContactName: String = ""
    @State private var newContactHandle: String = ""
    @State private var newContactRelation: String = ""
    @State private var hoveredDropTarget: SpandixDropActionTarget?
    @State private var dropToast: String?
    @State private var contactsAutoCloseToken = UUID()
    @State private var shortcutsAutoCloseToken = UUID()
    @State private var meetingAutoCloseToken = UUID()
    @State private var notesAutoCloseToken = UUID()
    @State private var tasksAutoCloseToken = UUID()

    private var visibleModes: [SpandixHomeHubMode] {
        var list: [SpandixHomeHubMode] = []
        if showCalendar && showWidgetCalendar { list.append(.calendar) }
        if showCalendar && showWidgetMeetings { list.append(.meetings) }
        if showWidgetNotes { list.append(.notes) }
        if showWidgetTasks { list.append(.tasks) }
        if showWidgetApps { list.append(.apps) }
        if showWidgetPhotos { list.append(.photos) }
        if showWidgetShortcuts { list.append(.shortcuts) }
        if showWidgetContacts { list.append(.contacts) }
        if showWidgetLinksDrop { list.append(.dropZone) }
        return list.isEmpty ? [.calendar] : list
    }

    private var effectiveMode: SpandixHomeHubMode {
        visibleModes.contains(homeHubMode) ? homeHubMode : (visibleModes.first ?? .calendar)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            modeBar

            Group {
                switch effectiveMode {
                case .calendar:
                    calendarContent()
                case .meetings:
                    meetingsPanel
                case .notes:
                    notesPanel
                case .tasks:
                    tasksPanel
                case .apps:
                    appsPanel
                case .photos:
                    photosPanel
                case .shortcuts:
                    shortcutsPanel
                case .contacts:
                    contactsPanel
                case .dropZone:
                    dropAndLinksPanel
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .onAppear {
            if availableShortcuts.isEmpty {
                Task {
                    availableShortcuts = await SpandixHomeHubActions.listInstalledShortcuts()
                }
            }
            contactsService.refreshAuthorizationAndLoadIfAuthorized()
        }
        .onChange(of: showMacContactsPicker) { _, presented in
            vm.setAutoCloseSuppression(presented || showAddContactSheet, token: contactsAutoCloseToken)
        }
        .onChange(of: showAddContactSheet) { _, presented in
            vm.setAutoCloseSuppression(presented || showMacContactsPicker, token: contactsAutoCloseToken)
        }
        .onChange(of: showShortcutPickerPopover) { _, presented in
            vm.setAutoCloseSuppression(presented, token: shortcutsAutoCloseToken)
        }
        .onChange(of: showNewMeetingPopover) { _, presented in
            vm.setAutoCloseSuppression(presented, token: meetingAutoCloseToken)
        }
        .onChange(of: showNewNotePopover) { _, presented in
            vm.setAutoCloseSuppression(presented, token: notesAutoCloseToken)
        }
        .onChange(of: showNewTaskPopover) { _, presented in
            vm.setAutoCloseSuppression(presented, token: tasksAutoCloseToken)
        }
    }

    private var modeBar: some View {
        HStack(spacing: 4) {
            ForEach(visibleModes) { mode in
                let isSelected = effectiveMode == mode
                Button {
                    withAnimation(.smooth(duration: 0.16)) {
                        homeHubMode = mode
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: mode.systemImage)
                            .font(.system(size: 9.5, weight: .semibold))
                        if isSelected {
                            Text(mode.label)
                                .font(.system(size: 10, weight: .semibold))
                                .lineLimit(1)
                        }
                    }
                    .foregroundStyle(isSelected ? .white : .white.opacity(0.6))
                    .padding(.horizontal, isSelected ? 7 : 5)
                    .padding(.vertical, 3.5)
                    .background(
                        Capsule()
                            .fill(isSelected ? SpandixBrand.Colors.electricBlue.opacity(0.32) : Color.white.opacity(0.07))
                    )
                }
                .buttonStyle(.plain)
                .help(mode.label)
                .accessibilityLabel(mode.label)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - Meeting Schedules Panel

    private var meetingsPanel: some View {
        let now = Date()
        let endOfTomorrow = Calendar.current.date(byAdding: .day, value: 2, to: Calendar.current.startOfDay(for: now)) ?? now.addingTimeInterval(86400)
        let upcomingMeetings = calendarManager.events
            .filter { !$0.isAllDay && $0.end > now && $0.start <= endOfTomorrow }
            .sorted { $0.start < $1.start }

        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("Meeting Schedule")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.65))
                Spacer()
                if !calendarManager.hasCalendarAccess {
                    Button("Grant Access") {
                        Task { await calendarManager.checkCalendarAuthorization(openSettingsIfDenied: true) }
                    }
                    .font(.system(size: 9.5, weight: .semibold))
                    .buttonStyle(.link)
                }
                Button {
                    meetingSaveError = nil
                    showNewMeetingPopover.toggle()
                } label: {
                    Label("Add Meeting", systemImage: "plus.circle.fill")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(SpandixBrand.Colors.electricBlue)
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showNewMeetingPopover, arrowEdge: .bottom) {
                    newMeetingPopover
                }
            }

            if upcomingMeetings.isEmpty {
                VStack(spacing: 4) {
                    Image(systemName: "calendar.badge.checkmark")
                        .font(.system(size: 18))
                        .foregroundStyle(SpandixBrand.Colors.electricBlue)
                    Text("No upcoming meetings")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                    Text("Today's meetings & Join links show here automatically")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.white.opacity(0.45))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: 96)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.05)))
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 5) {
                        ForEach(upcomingMeetings.prefix(6)) { event in
                            let joinURL = SpandixMeetingHelper.extractMeetingURL(from: event)
                            HStack(spacing: 7) {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(Color(nsColor: event.calendar.color))
                                    .frame(width: 3, height: 24)

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(event.title)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Text(SpandixMeetingHelper.relativeScheduleLabel(start: event.start, end: event.end, now: now))
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(event.start <= now ? .green : .white.opacity(0.55))
                                }
                                Spacer(minLength: 4)

                                if let joinURL {
                                    Button {
                                        NSWorkspace.shared.open(joinURL)
                                    } label: {
                                        Text("Join")
                                            .font(.system(size: 9.5, weight: .semibold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3.5)
                                            .background(Capsule().fill(Color.green.opacity(0.75)))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.06)))
                        }
                    }
                }
                .frame(maxHeight: 98)
            }
        }
    }

    private var newMeetingPopover: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Schedule Meeting")
                .font(.headline)
            Text("Saves directly to your Apple Calendar & updates live.")
                .font(.caption)
                .foregroundStyle(.secondary)

            TextField("Meeting Title", text: $meetingTitle)
                .textFieldStyle(.roundedBorder)

            DatePicker("Start", selection: $meetingStartDate, displayedComponents: [.date, .hourAndMinute])
                .datePickerStyle(.compact)
                .font(.caption)

            Picker("Duration", selection: $meetingDurationMinutes) {
                Text("15 min").tag(15)
                Text("30 min").tag(30)
                Text("45 min").tag(45)
                Text("60 min").tag(60)
            }
            .pickerStyle(.segmented)
            .controlSize(.small)

            TextField("Meeting Link (Zoom / Meet / URL, optional)", text: $meetingLink)
                .textFieldStyle(.roundedBorder)

            if !calendarManager.eventCalendars.isEmpty {
                Picker("Calendar", selection: $meetingSelectedCalendarID) {
                    Text("Default Calendar").tag("")
                    ForEach(calendarManager.eventCalendars) { cal in
                        Text(cal.title).tag(cal.id)
                    }
                }
                .pickerStyle(.menu)
                .controlSize(.small)
            }

            if let meetingSaveError {
                Text(meetingSaveError)
                    .font(.caption2)
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button(isSavingMeeting ? "Saving…" : "Add to Calendar") {
                    isSavingMeeting = true
                    meetingSaveError = nil
                    Task {
                        let res = await calendarManager.createMeeting(
                            title: meetingTitle,
                            startDate: meetingStartDate,
                            durationMinutes: meetingDurationMinutes,
                            meetingURLString: meetingLink,
                            notes: nil,
                            calendarID: meetingSelectedCalendarID.isEmpty ? nil : meetingSelectedCalendarID
                        )
                        await MainActor.run {
                            isSavingMeeting = false
                            switch res {
                            case .success:
                                meetingTitle = ""
                                meetingLink = ""
                                showNewMeetingPopover = false
                            case .failure(let error):
                                meetingSaveError = error.localizedDescription
                            }
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isSavingMeeting || meetingTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(14)
        .frame(width: 280)
    }

    // MARK: - Quick Notes Panel

    private var notesPanel: some View {
        let sorted = quickNotes.sorted { ($0.isPinned ? 1 : 0, $0.updatedAt) > ($1.isPinned ? 1 : 0, $1.updatedAt) }
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("Quick Notes")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.65))
                Spacer()
                Button {
                    showNewNotePopover.toggle()
                } label: {
                    Label("Add Note", systemImage: "plus.circle.fill")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(SpandixBrand.Colors.electricBlue)
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showNewNotePopover, arrowEdge: .bottom) {
                    newNotePopover
                }
            }

            if sorted.isEmpty {
                Button { showNewNotePopover = true } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "note.text.badge.plus")
                            .font(.system(size: 18))
                            .foregroundStyle(SpandixBrand.Colors.electricBlue)
                        Text("Create a quick note")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.85))
                        Text("Stored locally on your Mac")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .frame(maxWidth: .infinity, maxHeight: 94)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.05)))
                }
                .buttonStyle(.plain)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 5) {
                        ForEach(sorted) { note in
                            HStack(spacing: 7) {
                                Image(systemName: note.isPinned ? "pin.fill" : "note.text")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(note.isPinned ? .yellow : SpandixBrand.Colors.electricBlue)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(note.title.isEmpty ? "Untitled Note" : note.title)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    if !note.body.isEmpty {
                                        Text(note.body)
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(.white.opacity(0.62))
                                            .lineLimit(1)
                                    }
                                }
                                Spacer(minLength: 4)
                                Button {
                                    let full = [note.title, note.body].filter { !$0.isEmpty }.joined(separator: "\n")
                                    SpandixDropRouter.copyToPasteboard(full)
                                    copiedNoteID = note.id
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                                        if copiedNoteID == note.id { copiedNoteID = nil }
                                    }
                                } label: {
                                    Image(systemName: copiedNoteID == note.id ? "checkmark.circle.fill" : "doc.on.doc")
                                        .font(.system(size: 10))
                                        .foregroundStyle(copiedNoteID == note.id ? .green : .white.opacity(0.75))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.06)))
                            .contextMenu {
                                Button(note.isPinned ? "Unpin" : "Pin Note") {
                                    if let idx = quickNotes.firstIndex(where: { $0.id == note.id }) {
                                        quickNotes[idx].isPinned.toggle()
                                    }
                                }
                                Button("Delete", role: .destructive) {
                                    quickNotes.removeAll { $0.id == note.id }
                                }
                            }
                        }
                    }
                }
                .frame(maxHeight: 96)
            }
        }
    }

    private var newNotePopover: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Add Quick Note")
                .font(.headline)
            TextField("Title", text: $newNoteTitle)
                .textFieldStyle(.roundedBorder)
            TextField("Note details…", text: $newNoteBody, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(3...5)
            HStack {
                Spacer()
                Button("Save Note") {
                    let t = newNoteTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                    let b = newNoteBody.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !t.isEmpty || !b.isEmpty else { return }
                    quickNotes.insert(SpandixQuickNote(title: t, body: b), at: 0)
                    newNoteTitle = ""
                    newNoteBody = ""
                    showNewNotePopover = false
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(14)
        .frame(width: 250)
    }

    // MARK: - Tasks Panel

    private var tasksPanel: some View {
        let pendingCount = quickTasks.filter { !$0.isCompleted }.count
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                TextField("New task…", text: $newTaskTitle)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11))
                    .onTapGesture {
                        NSApp.activate(ignoringOtherApps: true)
                        NSApp.keyWindow?.makeKey()
                    }
                    .onSubmit { addQuickTask() }

                Button {
                    let trimmed = newTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                    if trimmed.isEmpty {
                        showNewTaskPopover.toggle()
                    } else {
                        addQuickTask()
                    }
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(SpandixBrand.Colors.electricBlue)
                }
                .buttonStyle(.plain)
                .help("Add Task")
                .popover(isPresented: $showNewTaskPopover, arrowEdge: .bottom) {
                    newTaskPopover
                }

                if quickTasks.contains(where: \.isCompleted) {
                    Button {
                        quickTasks.removeAll { $0.isCompleted }
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .buttonStyle(.plain)
                    .help("Clear completed tasks")
                }
            }

            if quickTasks.isEmpty {
                Button {
                    showNewTaskPopover = true
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: "checklist")
                            .font(.system(size: 16))
                            .foregroundStyle(SpandixBrand.Colors.electricBlue)
                        Text("Click + or type above to add a task")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                    .frame(maxWidth: .infinity, maxHeight: 72)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.05)))
                }
                .buttonStyle(.plain)
            } else {
                Text("\(pendingCount) remaining")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 4) {
                        ForEach(quickTasks) { task in
                            HStack(spacing: 7) {
                                Button {
                                    if let idx = quickTasks.firstIndex(where: { $0.id == task.id }) {
                                        quickTasks[idx].isCompleted.toggle()
                                    }
                                } label: {
                                    Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 13))
                                        .foregroundStyle(task.isCompleted ? .green : .white.opacity(0.75))
                                }
                                .buttonStyle(.plain)

                                Text(task.title)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .strikethrough(task.isCompleted)
                                    .foregroundStyle(task.isCompleted ? .white.opacity(0.45) : .white)
                                    .lineLimit(1)

                                Spacer(minLength: 4)

                                Button {
                                    quickTasks.removeAll { $0.id == task.id }
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9))
                                        .foregroundStyle(.white.opacity(0.45))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3.5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Color.white.opacity(0.06)))
                        }
                    }
                }
                .frame(maxHeight: 68)
            }
        }
    }

    private var newTaskPopover: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Add Task")
                .font(.headline)
            TextField("Task title (e.g. Send release build)", text: $popoverTaskTitle)
                .textFieldStyle(.roundedBorder)
                .onSubmit {
                    savePopoverTask()
                }
            HStack {
                Spacer()
                Button("Add Task") {
                    savePopoverTask()
                }
                .buttonStyle(.borderedProminent)
                .disabled(popoverTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(14)
        .frame(width: 240)
    }

    private func savePopoverTask() {
        let trimmed = popoverTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        quickTasks.insert(SpandixQuickTask(title: trimmed), at: 0)
        popoverTaskTitle = ""
        showNewTaskPopover = false
    }

    private func addQuickTask() {
        let trimmed = newTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        quickTasks.insert(SpandixQuickTask(title: trimmed), at: 0)
        newTaskTitle = ""
    }

    // MARK: - Quick App Switcher

    private var appsPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 48, maximum: 60), spacing: 6)], spacing: 6) {
                ForEach(pinnedApps) { app in
                    Button {
                        SpandixHomeHubActions.launchApp(app)
                    } label: {
                        VStack(spacing: 3) {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: app.path))
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 26, height: 26)
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            Text(app.name)
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.85))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Open \(app.name)") {
                            SpandixHomeHubActions.launchApp(app)
                        }
                        Button("Remove", role: .destructive) {
                            pinnedApps.removeAll { $0.id == app.id }
                        }
                    }
                }

                Button(action: pickAppPanel) {
                    VStack(spacing: 3) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(SpandixBrand.Colors.electricBlue)
                            .frame(width: 26, height: 26)
                        Text("Add App")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.7))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.white.opacity(0.14), style: StrokeStyle(lineWidth: 1, dash: [3]))
                    )
                }
                .buttonStyle(.plain)
            }
            .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                handleAppDrop(providers)
            }
        }
    }

    private func pickAppPanel() {
        let token = UUID()
        vm.setAutoCloseSuppression(true, token: token)
        let panel = NSOpenPanel()
        panel.title = "Choose Application for SPANDIX"
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        if panel.runModal() == .OK {
            for url in panel.urls {
                if let entry = SpandixHomeHubActions.appEntry(from: url),
                   !pinnedApps.contains(where: { $0.path == entry.path }) {
                    pinnedApps.append(entry)
                }
            }
        }
        vm.setAutoCloseSuppression(false, token: token)
    }

    private func handleAppDrop(_ providers: [NSItemProvider]) -> Bool {
        Task { @MainActor in
            for provider in providers {
                if let url = await loadFileURL(from: provider),
                   let entry = SpandixHomeHubActions.appEntry(from: url),
                   !pinnedApps.contains(where: { $0.path == entry.path }) {
                    pinnedApps.append(entry)
                }
            }
        }
        return true
    }

    // MARK: - Personal Photo Frame

    private var photosPanel: some View {
        let validPaths = pinnedPhotoPaths.filter { FileManager.default.fileExists(atPath: $0) }
        return ZStack(alignment: .bottomTrailing) {
            if let path = validPaths.indices.contains(selectedPhotoIndex) ? validPaths[selectedPhotoIndex] : validPaths.first,
               let image = NSImage(contentsOfFile: path) {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(maxWidth: .infinity, maxHeight: 112)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        HStack(spacing: 4) {
                            if validPaths.count > 1 {
                                Button {
                                    selectedPhotoIndex = (selectedPhotoIndex + 1) % validPaths.count
                                } label: {
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 20, height: 20)
                                        .background(.black.opacity(0.55))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                            }
                            Button(action: pickPhotoPanel) {
                                Image(systemName: "plus")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 20, height: 20)
                                    .background(.black.opacity(0.55))
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(6)
                    }
                    .contextMenu {
                        Button("Add Photos…") { pickPhotoPanel() }
                        Button("Remove Current Photo", role: .destructive) {
                            pinnedPhotoPaths.removeAll { $0 == path }
                            selectedPhotoIndex = 0
                        }
                    }
            } else {
                Button(action: pickPhotoPanel) {
                    VStack(spacing: 5) {
                        Image(systemName: "photo.badge.plus")
                            .font(.system(size: 20))
                            .foregroundStyle(SpandixBrand.Colors.electricBlue)
                        Text("Add or Drop Photo")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.8))
                        Text("Stored locally on your Mac")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .frame(maxWidth: .infinity, maxHeight: 108)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.white.opacity(0.05))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(Color.white.opacity(0.14), style: StrokeStyle(lineWidth: 1, dash: [4]))
                            )
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .onDrop(of: [.fileURL, .image], isTargeted: nil) { providers in
            SpandixDropRouter.perform(target: .photos, providers: providers)
            return true
        }
    }

    private func pickPhotoPanel() {
        let token = UUID()
        vm.setAutoCloseSuppression(true, token: token)
        let panel = NSOpenPanel()
        panel.title = "Choose Photos for SPANDIX"
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = true
        if panel.runModal() == .OK {
            for url in panel.urls {
                if let stored = SpandixHomeHubActions.importLocalPhoto(from: url),
                   !pinnedPhotoPaths.contains(stored) {
                    pinnedPhotoPaths.append(stored)
                }
            }
        }
        vm.setAutoCloseSuppression(false, token: token)
    }

    // MARK: - Apple Shortcuts Runner

    private var shortcutsPanel: some View {
        let displayed = pinnedShortcuts.isEmpty ? Array(availableShortcuts.prefix(4)) : pinnedShortcuts
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(pinnedShortcuts.isEmpty ? "Detected Mac Shortcuts" : "Pinned Shortcuts")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                Button {
                    showShortcutPickerPopover.toggle()
                } label: {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 11.5))
                        .foregroundStyle(SpandixBrand.Colors.electricBlue)
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showShortcutPickerPopover, arrowEdge: .bottom) {
                    shortcutPickerPopover
                }
            }

            if displayed.isEmpty {
                Text("No Apple Shortcuts found yet. Create shortcuts in Apple's Shortcuts app or click +.")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.55))
                    .padding(.vertical, 8)
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(displayed, id: \.self) { shortcut in
                        let isRunning = runningShortcutName == shortcut
                        let isDone = lastCompletedShortcutName == shortcut
                        Button {
                            runningShortcutName = shortcut
                            Task {
                                let ok = await SpandixHomeHubActions.runShortcut(named: shortcut)
                                await MainActor.run {
                                    runningShortcutName = nil
                                    if ok {
                                        lastCompletedShortcutName = shortcut
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                            if lastCompletedShortcutName == shortcut {
                                                lastCompletedShortcutName = nil
                                            }
                                        }
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: isRunning ? "hourglass" : (isDone ? "checkmark.circle.fill" : "bolt.fill"))
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(isDone ? .green : SpandixBrand.Colors.electricBlue)
                                Text(shortcut)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.08)))
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            if pinnedShortcuts.contains(shortcut) {
                                Button("Unpin", role: .destructive) {
                                    pinnedShortcuts.removeAll { $0 == shortcut }
                                }
                            } else {
                                Button("Pin Shortcut") {
                                    pinnedShortcuts.append(shortcut)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var shortcutPickerPopover: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Pin Mac Shortcuts")
                .font(.headline)
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(availableShortcuts, id: \.self) { name in
                        let pinned = pinnedShortcuts.contains(name)
                        Button {
                            if pinned {
                                pinnedShortcuts.removeAll { $0 == name }
                            } else {
                                pinnedShortcuts.append(name)
                            }
                        } label: {
                            HStack {
                                Image(systemName: pinned ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(pinned ? .green : .secondary)
                                Text(name)
                                    .foregroundStyle(.primary)
                                Spacer()
                            }
                            .padding(.vertical, 2)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(width: 230, height: 190)
        }
        .padding(12)
    }

    // MARK: - Favorite Contacts (Mac Contacts Picker + Manual Entry)

    private var contactsPanel: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text("Favorite Contacts")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                Button {
                    if let url = URL(string: "findmy://") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    Label("Find My", systemImage: "location.circle.fill")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(SpandixBrand.Colors.electricBlue)
                }
                .buttonStyle(.plain)
                .help("Open Apple Find My")

                Button {
                    contactsService.refreshAuthorizationAndLoadIfAuthorized()
                    showMacContactsPicker.toggle()
                } label: {
                    Label("Contacts", systemImage: "person.crop.circle.fill.badge.checkmark")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.88))
                }
                .buttonStyle(.plain)
                .help("Select from your Mac Contacts")
                .popover(isPresented: $showMacContactsPicker, arrowEdge: .bottom) {
                    macContactsPickerPopover
                }

                Button {
                    showAddContactSheet.toggle()
                } label: {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.85))
                }
                .buttonStyle(.plain)
                .help("Add Contact Manually")
                .popover(isPresented: $showAddContactSheet, arrowEdge: .bottom) {
                    addContactPopover
                }
            }

            if favoriteContacts.isEmpty {
                HStack(spacing: 8) {
                    Button {
                        contactsService.refreshAuthorizationAndLoadIfAuthorized()
                        showMacContactsPicker = true
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: "person.2.crop.square.stack")
                                .font(.system(size: 16))
                                .foregroundStyle(SpandixBrand.Colors.electricBlue)
                            Text("Pick Mac Contact")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .frame(maxWidth: .infinity, maxHeight: 84)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.06)))
                    }
                    .buttonStyle(.plain)

                    Button {
                        showAddContactSheet = true
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: "person.badge.plus")
                                .font(.system(size: 16))
                                .foregroundStyle(.green)
                            Text("Add Manually")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .frame(maxWidth: .infinity, maxHeight: 84)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                }
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 5) {
                        ForEach(favoriteContacts) { contact in
                            HStack(spacing: 7) {
                                Circle()
                                    .fill(SpandixBrand.Colors.electricBlue.opacity(0.28))
                                    .frame(width: 24, height: 24)
                                    .overlay(
                                        Text(contact.initials)
                                            .font(.system(size: 9.5, weight: .bold))
                                            .foregroundStyle(.white)
                                    )

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(contact.name)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Text(contact.relationLabel.isEmpty ? contact.handle : contact.relationLabel)
                                        .font(.system(size: 9))
                                        .foregroundStyle(.white.opacity(0.55))
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 4)

                                contactActionButton(icon: "phone.fill", tint: .green, help: "Call") {
                                    if let url = contact.actionURL(for: .call) {
                                        NSWorkspace.shared.open(url)
                                    }
                                }
                                contactActionButton(icon: "video.fill", tint: .mint, help: "FaceTime") {
                                    if let url = contact.actionURL(for: .faceTime) {
                                        NSWorkspace.shared.open(url)
                                    }
                                }
                                contactActionButton(icon: "message.fill", tint: SpandixBrand.Colors.electricBlue, help: "Message") {
                                    if let url = contact.actionURL(for: .message) {
                                        NSWorkspace.shared.open(url)
                                    }
                                }
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.06)))
                            .contextMenu {
                                Button("Open Find My") {
                                    if let url = contact.actionURL(for: .findMy) {
                                        NSWorkspace.shared.open(url)
                                    }
                                }
                                Button("Remove", role: .destructive) {
                                    favoriteContacts.removeAll { $0.id == contact.id }
                                }
                            }
                        }
                    }
                }
                .frame(maxHeight: 96)
            }
        }
    }

    private var macContactsPickerPopover: some View {
        let query = macContactSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = contactsService.systemContacts.filter { item in
            query.isEmpty
                || item.fullName.lowercased().contains(query)
                || item.primaryHandle.lowercased().contains(query)
        }

        return VStack(alignment: .leading, spacing: 8) {
            Text("Mac Contacts")
                .font(.headline)

            if !contactsService.isAuthorized {
                Text("Allow Contacts access so you can pick favorites without typing numbers manually. All contacts stay locally on your Mac.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Allow Contacts Access") {
                        contactsService.requestContactsAccess()
                    }
                    .buttonStyle(.borderedProminent)
                    if contactsService.authorizationStatus == .denied {
                        Button("Open Settings") {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Contacts") {
                                NSWorkspace.shared.open(url)
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                }
            } else {
                TextField("Search contacts…", text: $macContactSearchText)
                    .textFieldStyle(.roundedBorder)

                if contactsService.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 120)
                } else if filtered.isEmpty {
                    Text("No matching contacts with phone or email found.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 90)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(filtered.prefix(60)) { contact in
                                let isPinned = favoriteContacts.contains { $0.sanitizedHandle == contact.primaryHandle.replacingOccurrences(of: " ", with: "") }
                                Button {
                                    if !isPinned {
                                        favoriteContacts.append(
                                            SpandixFavoriteContact(
                                                name: contact.fullName,
                                                handle: contact.primaryHandle,
                                                relationLabel: contact.label
                                            )
                                        )
                                    } else {
                                        favoriteContacts.removeAll { $0.sanitizedHandle == contact.primaryHandle.replacingOccurrences(of: " ", with: "") }
                                    }
                                } label: {
                                    HStack {
                                        Image(systemName: isPinned ? "star.fill" : "star")
                                            .foregroundStyle(isPinned ? .yellow : .secondary)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(contact.fullName)
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundStyle(.primary)
                                            Text(contact.primaryHandle)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                    }
                                    .padding(.vertical, 3)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .frame(height: 180)
                }
            }
        }
        .padding(12)
        .frame(width: 260)
    }

    private func contactActionButton(icon: String, tint: Color, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(tint.opacity(0.75))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private var addContactPopover: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Add Favorite Contact")
                .font(.headline)
            Text("Stored locally on this Mac only.")
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField("Name (e.g. Mom)", text: $newContactName)
                .textFieldStyle(.roundedBorder)
            TextField("Phone or Apple ID Email", text: $newContactHandle)
                .textFieldStyle(.roundedBorder)
            TextField("Label (optional, e.g. Family)", text: $newContactRelation)
                .textFieldStyle(.roundedBorder)
            HStack {
                Spacer()
                Button("Save") {
                    let trimmedName = newContactName.trimmingCharacters(in: .whitespacesAndNewlines)
                    let trimmedHandle = newContactHandle.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmedName.isEmpty, !trimmedHandle.isEmpty else { return }
                    favoriteContacts.append(
                        SpandixFavoriteContact(
                            name: trimmedName,
                            handle: trimmedHandle,
                            relationLabel: newContactRelation.trimmingCharacters(in: .whitespacesAndNewlines)
                        )
                    )
                    newContactName = ""
                    newContactHandle = ""
                    newContactRelation = ""
                    showAddContactSheet = false
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(14)
        .frame(width: 240)
    }

    // MARK: - 3-Target Drop & Pinned Links Panel

    private var dropAndLinksPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                ForEach(SpandixDropActionTarget.allCases) { target in
                    let isTargeted = hoveredDropTarget == target
                    VStack(spacing: 3) {
                        Image(systemName: target.systemImage)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(isTargeted ? .white : target.accentColor)
                        Text(target.label)
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(isTargeted ? target.accentColor.opacity(0.35) : Color.white.opacity(0.06))
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .stroke(isTargeted ? target.accentColor : Color.white.opacity(0.14), style: StrokeStyle(lineWidth: 1, dash: isTargeted ? [] : [3]))
                            )
                    )
                    .onDrop(
                        of: SpandixDropRouter.supportedTypes,
                        isTargeted: Binding(
                            get: { hoveredDropTarget == target },
                            set: { active in
                                if active {
                                    hoveredDropTarget = target
                                } else if hoveredDropTarget == target {
                                    hoveredDropTarget = nil
                                }
                            }
                        )
                    ) { providers in
                        SpandixDropRouter.perform(target: target, providers: providers) { msg in
                            dropToast = msg
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                if dropToast == msg { dropToast = nil }
                            }
                        }
                        hoveredDropTarget = nil
                        return true
                    }
                }
            }

            if let dropToast {
                Label(dropToast, systemImage: "checkmark.circle.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.green)
            } else if !pinnedLinks.isEmpty {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 4) {
                        ForEach(pinnedLinks.prefix(4)) { item in
                            HStack(spacing: 6) {
                                Image(systemName: "link")
                                    .font(.system(size: 10))
                                    .foregroundStyle(SpandixBrand.Colors.electricBlue)
                                Text(item.title)
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Button {
                                    SpandixDropRouter.copyToPasteboard(item.urlString)
                                    dropToast = "Copied \(item.displayHost)"
                                } label: {
                                    Image(systemName: "doc.on.doc")
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(.white.opacity(0.75))
                                }
                                .buttonStyle(.plain)
                                if let url = item.url {
                                    Button {
                                        NSWorkspace.shared.open(url)
                                    } label: {
                                        Image(systemName: "arrow.up.right.square")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(SpandixBrand.Colors.electricBlue)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3.5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Color.white.opacity(0.06)))
                            .contextMenu {
                                Button("Open Link") {
                                    if let url = item.url { NSWorkspace.shared.open(url) }
                                }
                                Button("Copy Link") {
                                    SpandixDropRouter.copyToPasteboard(item.urlString)
                                }
                                Button("Remove", role: .destructive) {
                                    pinnedLinks.removeAll { $0.id == item.id }
                                }
                            }
                        }
                    }
                }
                .frame(maxHeight: 54)
            } else {
                Text("Drop files, photos, or browser links above")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
    }

    private func loadFileURL(from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                if let url = item as? URL {
                    continuation.resume(returning: url)
                } else if let data = item as? Data,
                          let str = String(data: data, encoding: .utf8),
                          let url = URL(string: str) {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}
