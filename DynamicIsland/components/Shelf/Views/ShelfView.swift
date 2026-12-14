/*
 * Atoll (DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
 *
 * Originally from boring.notch project
 * Modified and adapted for Atoll (DynamicIsland)
 * See NOTICE for details.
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

import SwiftUI
import AppKit

private struct ShelfBackgroundClickCatcher: NSViewRepresentable {
    let onClick: () -> Void

    func makeNSView(context: Context) -> BackgroundClickView {
        let view = BackgroundClickView()
        view.onClick = onClick
        return view
    }

    func updateNSView(_ nsView: BackgroundClickView, context: Context) {
        nsView.onClick = onClick
    }

    final class BackgroundClickView: NSView {
        var onClick: (() -> Void)?

        override func mouseUp(with event: NSEvent) {
            onClick?()
        }
    }
}

private struct ShelfViewportSizeKey: PreferenceKey {
    static let defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) { value = nextValue() }
}

struct ShelfView: View {
    @EnvironmentObject var vm: DynamicIslandViewModel
    @StateObject var tvm = ShelfStateViewModel.shared
    @StateObject var selection = ShelfSelectionModel.shared
    @StateObject private var quickLookService = QuickLookService()
    @State private var autoCloseToken = UUID()
    @State private var viewportSize: CGSize = .zero
    @State private var activeDropTarget: SpandixDropActionTarget?
    @State private var openDropToast: String?
    private let spacing: CGFloat = 8

    var body: some View {
        HStack(spacing: 12) {
            FileShareView()
                .aspectRatio(1, contentMode: .fit)
                .environmentObject(vm)
            VStack(spacing: 8) {
                if !tvm.items.isEmpty || activeDropTarget != nil {
                    shelfActionBar
                }
                panel
                    .onDrop(of: SpandixDropRouter.supportedTypes, isTargeted: $vm.dragDetectorTargeting) { providers in
                        handleDrop(providers: providers)
                    }
            }
        }
        // Bind Quick Look to shelf selection. Skipped mid-marquee so a sweep
        // doesn't spawn a resolve Task per intermediate selection.
        .onChange(of: selection.selectedIDs) {
            guard !selection.isMarqueeSelecting else { return }
            updateQuickLookSelection()
        }
        .onChange(of: selection.isMarqueeSelecting) { _, active in
            if !active { updateQuickLookSelection() }
        }
        .onDisappear {
            vm.setAutoCloseSuppression(false, token: autoCloseToken)
        }
        .quickLookPresenter(using: quickLookService)
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard !selection.isDragging, !selection.isMarqueeSelecting else { return false }
        vm.dropEvent = true
        ShelfStateViewModel.shared.load(providers)
        return true
    }
    
    private func updateQuickLookSelection() {
        guard quickLookService.isQuickLookOpen && !selection.selectedIDs.isEmpty else { return }

        let selectedItems = selection.selectedItems(in: tvm.items)
        let capturedIDs = selection.selectedIDs

        Task {
            var urls: [URL] = []
            for item in selectedItems {
                if let fileURL = await ShelfStateViewModel.shared.resolveFileURLAsync(for: item) {
                    urls.append(fileURL)
                } else if case .link(let url) = item.kind {
                    urls.append(url)
                }
            }

            if !urls.isEmpty {
                await MainActor.run {
                    // Only update if selection hasn't changed since we started resolving
                    if selection.selectedIDs == capturedIDs {
                        quickLookService.updateSelection(urls: urls)
                    }
                }
            }
        }
    }

    var panel: some View {
        RoundedRectangle(cornerRadius: 16)
            .stroke(
                vm.dragDetectorTargeting
                    ? Color.accentColor.opacity(0.9)
                    : Color.white.opacity(0.1),
                style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [10])
            )
            .overlay {
                ZStack {
                    // Covers the ring between the padded content and the panel
                    // edge, plus the whole panel when the shelf is empty. The
                    // marquee overlay only spans the ScrollView's content.
                    ShelfBackgroundClickCatcher {
                        guard !selection.isDragging, !selection.isMarqueeSelecting else { return }
                        selection.clear()
                    }

                    content
                        .padding()
                }
            }
            .transaction { transaction in
                transaction.animation = vm.animation
            }
            .contentShape(Rectangle())
    }

    private var shelfActionBar: some View {
        HStack(spacing: 8) {
            if !tvm.items.isEmpty {
                Button {
                    Task { @MainActor in
                        var urls: [URL] = []
                        for item in tvm.items {
                            if let fileURL = await tvm.resolveFileURLAsync(for: item) {
                                urls.append(fileURL)
                            } else if case .link(let linkURL) = item.kind {
                                urls.append(linkURL)
                            }
                        }
                        if !urls.isEmpty {
                            AirDrop(files: urls).begin()
                        }
                    }
                } label: {
                    Label("Share \(tvm.items.count) via AirDrop", systemImage: "airdrop")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(SpandixBrand.Colors.electricBlue.opacity(0.36)))
                }
                .buttonStyle(.plain)

                Button {
                    tvm.items.forEach { tvm.remove($0) }
                } label: {
                    Label("Clear", systemImage: "trash")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)
            }

            if let openDropToast {
                Text(openDropToast)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.green)
            }
            Spacer(minLength: 0)
        }
    }

    var content: some View {
        Group {
            if tvm.isEmpty {
                VStack(spacing: 10) {
                    Text("Drop onto a target below")
                        .foregroundStyle(.white.opacity(0.78))
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))

                    HStack(spacing: 8) {
                        ForEach(SpandixDropActionTarget.allCases) { target in
                            let targeted = activeDropTarget == target
                            VStack(spacing: 4) {
                                Image(systemName: target.systemImage)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(targeted ? .white : target.accentColor)
                                Text(target.label)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.white)
                            }
                            .frame(maxWidth: .infinity, minHeight: 58)
                            .background(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(targeted ? target.accentColor.opacity(0.38) : Color.white.opacity(0.06))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .stroke(targeted ? target.accentColor : Color.white.opacity(0.14), lineWidth: targeted ? 1.5 : 0.75)
                                    )
                            )
                            .onDrop(
                                of: SpandixDropRouter.supportedTypes,
                                isTargeted: Binding(
                                    get: { activeDropTarget == target },
                                    set: { hit in
                                        if hit { activeDropTarget = target }
                                        else if activeDropTarget == target { activeDropTarget = nil }
                                    }
                                )
                            ) { providers in
                                vm.dropEvent = true
                                SpandixDropRouter.perform(target: target, providers: providers, openDestination: target != .airDrop) { msg in
                                    openDropToast = msg
                                }
                                activeDropTarget = nil
                                return true
                            }
                        }
                    }
                }
            } else {
                ScrollView(.horizontal) {
                    // The shelf can retain many items. An eager HStack creates
                    // every cell at once, which starts bookmark resolution,
                    // icon/thumbnail loading and drag-preview work for items
                    // that are still off-screen. Keep that work scoped to the
                    // visible cells as the user scrolls.
                    LazyHStack(spacing: spacing) {
                        ForEach(tvm.items) { item in
                            ShelfItemView(item: item)
                                .environmentObject(quickLookService)
                        }
                    }
                    // Stretch the content to at least the viewport so the
                    // marquee overlay also covers the gap right of the last item
                    // — that gap is where a rubber-band selection usually starts.
                    .frame(
                        minWidth: viewportSize.width,
                        minHeight: viewportSize.height,
                        alignment: .leading
                    )
                    .overlay {
                        ShelfMarqueeSelectionView(
                            onBackgroundClick: {
                                guard !selection.isDragging else { return }
                                selection.clear()
                            },
                            onActiveChange: { active in
                                vm.setAutoCloseSuppression(active, token: autoCloseToken)
                            }
                        )
                    }
                }
                .padding(-spacing)
                .scrollIndicators(.never)
                // Measures the ScrollView itself (the viewport), not its
                // content, so this only fires when the panel resizes.
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(key: ShelfViewportSizeKey.self, value: proxy.size)
                    }
                )
                .onPreferenceChange(ShelfViewportSizeKey.self) { viewportSize = $0 }
                .onDrop(of: [.fileURL, .url, .utf8PlainText, .plainText, .data], isTargeted: $vm.dragDetectorTargeting) { providers in
                    handleDrop(providers: providers)
                }
            }
        }
        .onAppear {
            ShelfStateViewModel.shared.cleanupInvalidItems()
        }
    }
}
