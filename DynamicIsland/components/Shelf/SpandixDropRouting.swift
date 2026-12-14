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

enum SpandixDropActionTarget: String, CaseIterable, Identifiable {
    case airDrop
    case photos
    case copyAndSave

    var id: String { rawValue }

    var label: String {
        switch self {
        case .airDrop: return "AirDrop"
        case .photos: return "Photos"
        case .copyAndSave: return "Copy & Save"
        }
    }

    var systemImage: String {
        switch self {
        case .airDrop: return "airdrop"
        case .photos: return "photo.badge.plus"
        case .copyAndSave: return "doc.on.clipboard.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .airDrop: return SpandixBrand.Colors.electricBlue
        case .photos: return Color.purple
        case .copyAndSave: return Color.green
        }
    }
}

struct SpandixExtractedDropPayload {
    var fileURLs: [URL] = []
    var webURLs: [URL] = []
    var texts: [String] = []
    var imageData: Data?

    var isEmpty: Bool {
        fileURLs.isEmpty && webURLs.isEmpty && texts.isEmpty && imageData == nil
    }
}

enum SpandixDropRouter {
    static let supportedTypes: [UTType] = [.fileURL, .url, .utf8PlainText, .plainText, .data, .image]

    /// Extracts URL from a `.webloc` property list or standard HTTP(S) string.
    static func resolveWebURL(fromWeblocAt url: URL) -> URL? {
        guard url.pathExtension.lowercased() == "webloc",
              let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let urlString = plist["URL"] as? String else {
            return nil
        }
        return sanitizedWebURL(from: urlString)
    }

    static func sanitizedWebURL(from rawString: String) -> URL? {
        let trimmed = rawString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" || scheme == "mailto" || scheme == "tel" || scheme == "facetime" else {
            return nil
        }
        return url
    }

    static func extractPayload(from providers: [NSItemProvider]) async -> SpandixExtractedDropPayload {
        var payload = SpandixExtractedDropPayload()

        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier),
               let fileURL = await loadFileURL(from: provider) {
                if let weblocURL = resolveWebURL(fromWeblocAt: fileURL) {
                    payload.webURLs.append(weblocURL)
                } else {
                    payload.fileURLs.append(fileURL)
                }
                continue
            }

            if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
               let url = await loadURL(from: provider) {
                if url.isFileURL {
                    payload.fileURLs.append(url)
                } else {
                    payload.webURLs.append(url)
                }
                continue
            }

            if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier),
               let data = await loadImageData(from: provider) {
                if payload.imageData == nil {
                    payload.imageData = data
                }
                continue
            }

            if provider.hasItemConformingToTypeIdentifier(UTType.utf8PlainText.identifier)
                || provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
               let text = await loadText(from: provider) {
                if let url = sanitizedWebURL(from: text) {
                    payload.webURLs.append(url)
                } else if !text.isEmpty {
                    payload.texts.append(text)
                }
            }
        }

        return payload
    }

    @MainActor
    static func perform(
        target: SpandixDropActionTarget,
        providers: [NSItemProvider],
        openDestination: Bool = true,
        onFeedback: ((String) -> Void)? = nil
    ) {
        Task { @MainActor in
            let payload = await extractPayload(from: providers)
            guard !payload.isEmpty else { return }

            switch target {
            case .airDrop:
                // Stage into Shelf so the user can inspect the files/links first and click
                // "Send via AirDrop" from inside the open notch (with 1-click preview/cancel).
                ShelfStateViewModel.shared.load(providers)
                if openDestination {
                    DynamicIslandViewCoordinator.shared.currentView = .shelf
                    AppDelegate.shared?.primaryActiveViewModel.open(target: .shelf)
                }
                onFeedback?("Staged for AirDrop — Review & Share")

            case .photos:
                var addedCount = 0
                for fileURL in payload.fileURLs {
                    if let storedPath = SpandixHomeHubActions.importLocalPhoto(from: fileURL),
                       !Defaults[.homePinnedPhotoPaths].contains(storedPath) {
                        Defaults[.homePinnedPhotoPaths].append(storedPath)
                        addedCount += 1
                    }
                }
                if addedCount == 0, let imageData = payload.imageData,
                   let storedPath = SpandixHomeHubActions.importLocalImageData(imageData),
                   !Defaults[.homePinnedPhotoPaths].contains(storedPath) {
                    Defaults[.homePinnedPhotoPaths].append(storedPath)
                    addedCount += 1
                }
                if addedCount > 0 {
                    Defaults[.showHomeWorkspaceHub] = true
                    Defaults[.showHomeWidgetPhotos] = true
                    Defaults[.homeHubMode] = .photos
                    if openDestination {
                        DynamicIslandViewCoordinator.shared.currentView = .home
                        AppDelegate.shared?.primaryActiveViewModel.open(target: .home)
                    }
                    onFeedback?("Saved to Photos")
                } else {
                    ShelfStateViewModel.shared.load(providers)
                    if openDestination {
                        DynamicIslandViewCoordinator.shared.currentView = .shelf
                        AppDelegate.shared?.primaryActiveViewModel.open(target: .shelf)
                    }
                    onFeedback?("Saved to Shelf")
                }

            case .copyAndSave:
                if let url = payload.webURLs.first {
                    copyToPasteboard(url.absoluteString)
                    pinWebURL(url)
                    Defaults[.showHomeWorkspaceHub] = true
                    Defaults[.showHomeWidgetLinksDrop] = true
                    Defaults[.homeHubMode] = .dropZone
                    if openDestination {
                        DynamicIslandViewCoordinator.shared.currentView = .home
                        AppDelegate.shared?.primaryActiveViewModel.open(target: .home)
                    }
                    onFeedback?("Link Copied & Pinned")
                } else if let text = payload.texts.first {
                    copyToPasteboard(text)
                    if openDestination, Defaults[.enableClipboardManager] {
                        DynamicIslandViewCoordinator.shared.currentView = .clipboard
                        AppDelegate.shared?.primaryActiveViewModel.open(target: .clipboard)
                    }
                    onFeedback?("Copied to Clipboard")
                } else if let imageData = payload.imageData,
                          let image = NSImage(data: imageData) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.writeObjects([image])
                    if openDestination, Defaults[.enableClipboardManager] {
                        DynamicIslandViewCoordinator.shared.currentView = .clipboard
                        AppDelegate.shared?.primaryActiveViewModel.open(target: .clipboard)
                    }
                    onFeedback?("Image Copied")
                } else if let firstFile = payload.fileURLs.first {
                    copyToPasteboard(firstFile.path)
                    ShelfStateViewModel.shared.load(providers)
                    if openDestination {
                        let targetTab: NotchViews = Defaults[.enableClipboardManager] ? .clipboard : .shelf
                        DynamicIslandViewCoordinator.shared.currentView = targetTab
                        AppDelegate.shared?.primaryActiveViewModel.open(target: targetTab)
                    }
                    onFeedback?("Path Copied & Saved")
                }
            }
        }
    }

    @MainActor
    static func pinWebURL(_ url: URL, customTitle: String? = nil) {
        let urlString = url.absoluteString
        guard !Defaults[.homePinnedLinks].contains(where: { $0.urlString == urlString }) else { return }
        let fallbackTitle = url.host?.replacingOccurrences(of: "www.", with: "") ?? urlString
        let resolvedTitle = (customTitle?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? fallbackTitle
        Defaults[.homePinnedLinks].insert(
            SpandixPinnedLink(title: resolvedTitle, urlString: urlString),
            at: 0
        )
    }

    static func copyToPasteboard(_ string: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(string, forType: .string)
    }

    private static func loadFileURL(from provider: NSItemProvider) async -> URL? {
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

    private static func loadURL(from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { item, _ in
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

    private static func loadText(from provider: NSItemProvider) async -> String? {
        let identifier = provider.hasItemConformingToTypeIdentifier(UTType.utf8PlainText.identifier)
            ? UTType.utf8PlainText.identifier
            : UTType.plainText.identifier
        return await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: identifier, options: nil) { item, _ in
                if let str = item as? String {
                    continuation.resume(returning: str)
                } else if let data = item as? Data,
                          let str = String(data: data, encoding: .utf8) {
                    continuation.resume(returning: str)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private static func loadImageData(from provider: NSItemProvider) async -> Data? {
        await withCheckedContinuation { continuation in
            provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                continuation.resume(returning: data)
            }
        }
    }
}
