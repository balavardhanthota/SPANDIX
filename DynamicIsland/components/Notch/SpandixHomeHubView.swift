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
import Defaults
import Foundation
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Home Hub Local Data Models

enum SpandixHomeHubMode: String, CaseIterable, Codable, Defaults.Serializable, Identifiable {
    case calendar
    case apps
    case photos
    case shortcuts
    case contacts
    case dropZone

    var id: String { rawValue }

    var label: String {
        switch self {
        case .calendar: return "Calendar"
        case .apps: return "Apps"
        case .photos: return "Photos"
        case .shortcuts: return "Shortcuts"
        case .contacts: return "Contacts"
        case .dropZone: return "Drop"
        }
    }

    var systemImage: String {
        switch self {
        case .calendar: return "calendar"
        case .apps: return "square.grid.2x2.fill"
        case .photos: return "photo.on.rectangle.angled"
        case .shortcuts: return "bolt.circle.fill"
        case .contacts: return "person.2.fill"
        case .dropZone: return "tray.and.arrow.down.fill"
        }
    }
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

enum ContactQuickAction {
    case call
    case faceTime
    case message
    case findMy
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
    @Default(.homeHubMode) private var homeHubMode
    @Default(.homePinnedApps) private var pinnedApps
    @Default(.homePinnedPhotoPaths) private var pinnedPhotoPaths
    @Default(.homePinnedShortcuts) private var pinnedShortcuts
    @Default(.homeFavoriteContacts) private var favoriteContacts
    @Default(.showCalendar) private var showCalendar

    @ViewBuilder let calendarContent: () -> CalendarContent

    @State private var selectedPhotoIndex: Int = 0
    @State private var availableShortcuts: [String] = []
    @State private var runningShortcutName: String?
    @State private var lastCompletedShortcutName: String?
    @State private var showAddContactSheet = false
    @State private var showShortcutPickerPopover = false
    @State private var newContactName: String = ""
    @State private var newContactHandle: String = ""
    @State private var newContactRelation: String = ""
    @State private var isDropTargeted = false

    private var visibleModes: [SpandixHomeHubMode] {
        var list: [SpandixHomeHubMode] = []
        if showCalendar { list.append(.calendar) }
        list.append(contentsOf: [.apps, .photos, .shortcuts, .contacts, .dropZone])
        return list
    }

    private var effectiveMode: SpandixHomeHubMode {
        if !showCalendar && homeHubMode == .calendar {
            return .apps
        }
        return homeHubMode
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            modeBar

            Group {
                switch effectiveMode {
                case .calendar:
                    calendarContent()
                case .apps:
                    appsPanel
                case .photos:
                    photosPanel
                case .shortcuts:
                    shortcutsPanel
                case .contacts:
                    contactsPanel
                case .dropZone:
                    dropAndAirDropPanel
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
        vm.setAutoCloseSuppression(true, token: UUID())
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
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            Task { @MainActor in
                for provider in providers {
                    if let url = await loadFileURL(from: provider),
                       let storedPath = SpandixHomeHubActions.importLocalPhoto(from: url),
                       !pinnedPhotoPaths.contains(storedPath) {
                        pinnedPhotoPaths.append(storedPath)
                    }
                }
            }
            return true
        }
    }

    private func pickPhotoPanel() {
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

    // MARK: - Favorite Contacts (Call / FaceTime / Messages / Find My)

    private var contactsPanel: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("Favorite Contacts (Local)")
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
                    showAddContactSheet.toggle()
                } label: {
                    Image(systemName: "person.crop.circle.badge.plus")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.85))
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showAddContactSheet, arrowEdge: .bottom) {
                    addContactPopover
                }
            }

            if favoriteContacts.isEmpty {
                Button {
                    showAddContactSheet = true
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "phone.circle")
                            .font(.system(size: 18))
                            .foregroundStyle(SpandixBrand.Colors.electricBlue)
                        Text("Add Favorite Contacts")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.8))
                        Text("Quick Call • FaceTime • Message • Find My")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .frame(maxWidth: .infinity, maxHeight: 92)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.05)))
                }
                .buttonStyle(.plain)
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

    // MARK: - Drag to Drop / AirDrop Panel

    private var dropAndAirDropPanel: some View {
        VStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isDropTargeted ? SpandixBrand.Colors.electricBlue.opacity(0.22) : Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(
                            isDropTargeted ? SpandixBrand.Colors.electricBlue : Color.white.opacity(0.16),
                            style: StrokeStyle(lineWidth: 1, dash: [4])
                        )
                )
                .overlay {
                    VStack(spacing: 4) {
                        Image(systemName: "airdrop")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(isDropTargeted ? .white : SpandixBrand.Colors.electricBlue)
                        Text("Drag files here for AirDrop")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.88))
                        Text("Or open Shelf to store temporarily")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    .padding(6)
                }
                .frame(maxWidth: .infinity, maxHeight: 82)
                .onDrop(of: [.fileURL, .url, .utf8PlainText, .plainText, .data, .image], isTargeted: $isDropTargeted) { providers in
                    Task { @MainActor in
                        var urls: [URL] = []
                        for provider in providers {
                            if let url = await loadFileURL(from: provider) {
                                urls.append(url)
                            }
                        }
                        if !urls.isEmpty {
                            AirDrop(files: urls).begin()
                        } else {
                            ShelfStateViewModel.shared.load(providers)
                        }
                    }
                    return true
                }

            HStack(spacing: 6) {
                Button {
                    DynamicIslandViewCoordinator.shared.currentView = .shelf
                } label: {
                    Label("Open Shelf", systemImage: "tray.fill")
                        .font(.system(size: 10.5, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)

                Button {
                    pickFileForAirDrop()
                } label: {
                    Label("Send File…", systemImage: "paperplane.fill")
                        .font(.system(size: 10.5, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 7).fill(SpandixBrand.Colors.electricBlue.opacity(0.28)))
                }
                .buttonStyle(.plain)
            }
            .foregroundStyle(.white)
        }
    }

    private func pickFileForAirDrop() {
        let panel = NSOpenPanel()
        panel.title = "Send via AirDrop"
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        if panel.runModal() == .OK, !panel.urls.isEmpty {
            AirDrop(files: panel.urls).begin()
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
