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
import SwiftUI

/// Live in-notch customization popover launched from the top-right Customize button.
/// Allows toggling Home widgets (Mirror, Calendar, Hub), resizing notch/pill dimensions,
/// configuring color coding, edge lights, glass surfaces, and drag-and-drop targets
/// directly without opening the full Settings window.
struct NotchCustomizePopover: View {
    @EnvironmentObject private var vm: DynamicIslandViewModel
    @Default(.enableMinimalisticUI) private var enableMinimalisticUI
    @Default(.showMirror) private var showMirror
    @Default(.showCalendar) private var showCalendar
    @Default(.showHomeWorkspaceHub) private var showHomeWorkspaceHub
    @Default(.showStandardMediaControls) private var showStandardMediaControls
    @Default(.enableLyrics) private var enableLyrics
    @Default(.showDropTargetsOnDrag) private var showDropTargetsOnDrag
    @Default(.showHomeWidgetCalendar) private var showWidgetCalendar
    @Default(.showHomeWidgetMeetings) private var showWidgetMeetings
    @Default(.showHomeWidgetNotes) private var showWidgetNotes
    @Default(.showHomeWidgetTasks) private var showWidgetTasks
    @Default(.showHomeWidgetApps) private var showWidgetApps
    @Default(.showHomeWidgetPhotos) private var showWidgetPhotos
    @Default(.showHomeWidgetShortcuts) private var showWidgetShortcuts
    @Default(.showHomeWidgetContacts) private var showWidgetContacts
    @Default(.showHomeWidgetLinksDrop) private var showWidgetLinksDrop

    // Sizing
    @Default(.openNotchWidth) private var openNotchWidth
    @Default(.openNotchHeight) private var openNotchHeight
    @Default(.minimalisticOpenNotchWidth) private var minimalisticOpenNotchWidth
    @Default(.minimalisticOpenNotchHeight) private var minimalisticOpenNotchHeight
    @Default(.closedNotchWidth) private var closedNotchWidth
    @Default(.customizePhysicalNotchWidth) private var customizePhysicalNotchWidth

    // Color Coding & Visual Style
    @Default(.playerColorTinting) private var playerColorTinting
    @Default(.coloredSpectrogram) private var coloredSpectrogram
    @Default(.useColorCodedVolumeDisplay) private var useColorCodedVolumeDisplay
    @Default(.useColorCodedBatteryDisplay) private var useColorCodedBatteryDisplay
    @Default(.enableEdgeLights) private var enableEdgeLights
    @Default(.edgeLightStyle) private var edgeLightStyle
    @Default(.enableNotchGlossy) private var enableNotchGlossy
    @Default(.enableNotchLiquidGlass) private var enableNotchLiquidGlass
    @Default(.externalDisplayStyle) private var externalDisplayStyle

    var onHoverChanged: (Bool) -> Void = { _ in }

    private var effectiveOpenWidth: CGFloat {
        if enableMinimalisticUI {
            return minimalisticOpenNotchWidth > 0 ? minimalisticOpenNotchWidth : 420
        }
        return openNotchWidth
    }

    private var effectiveOpenHeight: CGFloat {
        if enableMinimalisticUI {
            return minimalisticOpenNotchHeight > 0 ? minimalisticOpenNotchHeight : 194
        }
        return openNotchHeight
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 12) {
                headerRow
                Divider()
                widgetsSection
                Divider()
                sizeSection
                Divider()
                colorsAndEffectsSection
                Divider()
                dropBehaviorSection
            }
            .padding(14)
        }
        .frame(width: 310, height: 420)
        .onHover { hovering in
            onHoverChanged(hovering)
        }
    }

    private var headerRow: some View {
        HStack {
            Label("Customize SPANDIX", systemImage: "slider.horizontal.3")
                .font(.system(size: 13, weight: .semibold))
            Spacer()
            Button("All Settings…") {
                SettingsWindowController.shared.showWindow()
            }
            .buttonStyle(.link)
            .font(.caption)
        }
    }

    private var widgetsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("Home Widgets")
            Toggle("Mirror (Camera Widget)", isOn: $showMirror)
            Toggle("Calendar", isOn: $showCalendar)
            Toggle("SPANDIX Home Hub", isOn: $showHomeWorkspaceHub)
            if enableMinimalisticUI {
                Defaults.Toggle(key: .showMinimalisticQuickBar) {
                    Text("Minimalistic Quick Bar (Tasks, Notes, Meetings)")
                }
            }
            Toggle("Media Player", isOn: $showStandardMediaControls)
                .disabled(enableMinimalisticUI)
            Toggle("Show Lyrics", isOn: $enableLyrics)

            if showHomeWorkspaceHub {
                Divider().padding(.vertical, 2)
                sectionTitle("Home Hub Modules")
                Toggle("Calendar Panel", isOn: $showWidgetCalendar)
                Toggle("Meetings (Add & Join)", isOn: $showWidgetMeetings)
                Toggle("Quick Notes", isOn: $showWidgetNotes)
                Toggle("Tasks Checklist", isOn: $showWidgetTasks)
                Toggle("App Switcher", isOn: $showWidgetApps)
                Toggle("Photos Frame", isOn: $showWidgetPhotos)
                Toggle("Apple Shortcuts", isOn: $showWidgetShortcuts)
                Toggle("Favorite Contacts", isOn: $showWidgetContacts)
                Toggle("Links & Drop Bar", isOn: $showWidgetLinksDrop)
            }
        }
        .font(.system(size: 12))
    }

    private var sizeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("Notch / Pill Size")

            stepperRow(
                label: "Opened Length (L ↔ R)",
                valueText: "\(Int(effectiveOpenWidth.rounded())) px",
                onMinus: { adjustOpenWidth(by: -20) },
                onPlus: { adjustOpenWidth(by: 20) }
            )

            stepperRow(
                label: "Opened Height (T ↕ B)",
                valueText: "\(Int(effectiveOpenHeight.rounded())) px",
                onMinus: { adjustOpenHeight(by: -15) },
                onPlus: { adjustOpenHeight(by: 15) }
            )

            stepperRow(
                label: "Closed Length (L ↔ R)",
                valueText: "\(Int(closedNotchWidth.rounded())) px",
                onMinus: { adjustClosedWidth(by: -10) },
                onPlus: { adjustClosedWidth(by: 10) }
            )

            HStack {
                Picker("Shell Style", selection: $externalDisplayStyle) {
                    Text("Notch").tag(ExternalDisplayStyle.notch)
                    Text("Pill").tag(ExternalDisplayStyle.dynamicIsland)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .onChange(of: externalDisplayStyle) { _, _ in
                    NotificationCenter.default.post(name: Notification.Name.notchHeightChanged, object: nil)
                }

                Button("Reset") {
                    if enableMinimalisticUI {
                        minimalisticOpenNotchWidth = 0
                        minimalisticOpenNotchHeight = 0
                    } else {
                        openNotchWidth = currentRecommendedMinimumNotchWidth()
                        openNotchHeight = 200
                    }
                    closedNotchWidth = 150
                    NotificationCenter.default.post(name: Notification.Name.notchHeightChanged, object: nil)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .font(.system(size: 12))
    }

    private var colorsAndEffectsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("Color Coding & Surfaces")
            Toggle("Color-code player to album art", isOn: $playerColorTinting)
            Toggle("Color-coded audio spectrogram", isOn: $coloredSpectrogram)
            Toggle("Color-coded volume bar", isOn: $useColorCodedVolumeDisplay)
            Toggle("Color-coded battery bar", isOn: $useColorCodedBatteryDisplay)
            Toggle("Glossy highlight", isOn: $enableNotchGlossy)
            Toggle("Liquid Glass depth", isOn: $enableNotchLiquidGlass)
            Toggle("Edge Lights", isOn: $enableEdgeLights)

            if enableEdgeLights {
                Picker("Edge light theme", selection: $edgeLightStyle) {
                    ForEach(EdgeLightStyle.allCases) { style in
                        Text(style.localizedName).tag(style)
                    }
                }
                .pickerStyle(.menu)
                .controlSize(.small)
            }
        }
        .font(.system(size: 12))
    }

    private var dropBehaviorSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("Drag & Drop")
            Toggle("Show 3 Drop Targets (AirDrop / Photos / Copy)", isOn: $showDropTargetsOnDrag)
            Text("Drag files, photos, or web links over the pill to choose AirDrop, Photos, or Copy & Pin.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .font(.system(size: 12))
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
    }

    private func stepperRow(
        label: String,
        valueText: String,
        onMinus: @escaping () -> Void,
        onPlus: @escaping () -> Void
    ) -> some View {
        HStack {
            Text(label)
                .lineLimit(1)
            Spacer()
            Text(valueText)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            Button(action: onMinus) {
                Image(systemName: "minus")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            Button(action: onPlus) {
                Image(systemName: "plus")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }

    private func adjustOpenWidth(by delta: CGFloat) {
        let maxAllowed = maxAllowedNotchWidth()
        if enableMinimalisticUI {
            let next = min(max(effectiveOpenWidth + delta, minimalisticMinimumOpenNotchWidth), maxAllowed)
            minimalisticOpenNotchWidth = next
        } else {
            let minAllowed = currentRecommendedMinimumNotchWidth()
            let next = min(max(openNotchWidth + delta, minAllowed), maxAllowed)
            openNotchWidth = next
        }
    }

    private func adjustOpenHeight(by delta: CGFloat) {
        if enableMinimalisticUI {
            minimalisticOpenNotchHeight = min(max(effectiveOpenHeight + delta, minimalisticMinimumOpenNotchHeight), 380)
        } else {
            openNotchHeight = min(max(openNotchHeight + delta, 160), 420)
        }
    }

    private func adjustClosedWidth(by delta: CGFloat) {
        if !customizePhysicalNotchWidth {
            customizePhysicalNotchWidth = true
        }
        closedNotchWidth = min(max(closedNotchWidth + delta, 80), 420)
        NotificationCenter.default.post(name: Notification.Name.notchHeightChanged, object: nil)
    }
}
