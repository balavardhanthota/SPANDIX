/*
 * SPANDIX
 * Copyright (C) 2026 SPANDIX Contributors
 * Derived from Atoll (DynamicIsland), Copyright (C) 2024-2026 Atoll Contributors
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

/// SPANDIX brand design tokens and vector mark.
enum SpandixBrand {
    static let productName = "SPANDIX"
    static let tagline = "Your Mac. More Alive."

    enum Colors {
        static let deepCharcoal = Color(red: 0.055, green: 0.067, blue: 0.094)
        static let graphite = Color(red: 0.114, green: 0.133, blue: 0.180)
        static let softWhite = Color(red: 0.961, green: 0.969, blue: 0.980)
        static let neutralGrey = Color(red: 0.580, green: 0.639, blue: 0.722)
        static let electricBlue = Color(red: 0.310, green: 0.545, blue: 1.000)
        static let indigoPulse = Color(red: 0.388, green: 0.400, blue: 0.945)
    }
}

/// Crisp vector representation of the SPANDIX "Spanda" geometric mark.
struct SpandixMarkView: View {
    var size: CGFloat = 24
    var monochrome: Bool = false

    var body: some View {
        HStack(spacing: size * 0.14) {
            Capsule(style: .continuous)
                .fill(sideFill)
                .frame(width: max(2, size * 0.14), height: size * 0.48)

            Capsule(style: .continuous)
                .fill(coreFill)
                .frame(width: max(2.5, size * 0.18), height: size * 0.78)
                .overlay(alignment: .top) {
                    Circle()
                        .fill(Color.white.opacity(monochrome ? 0 : 0.9))
                        .frame(width: max(1.5, size * 0.08), height: max(1.5, size * 0.08))
                        .padding(.top, size * 0.12)
                }

            Capsule(style: .continuous)
                .fill(sideFill)
                .frame(width: max(2, size * 0.14), height: size * 0.48)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var sideFill: AnyShapeStyle {
        monochrome ? AnyShapeStyle(.primary) : AnyShapeStyle(SpandixBrand.Colors.softWhite)
    }

    private var coreFill: AnyShapeStyle {
        if monochrome {
            return AnyShapeStyle(.primary)
        }
        return AnyShapeStyle(
            LinearGradient(
                colors: [SpandixBrand.Colors.electricBlue, SpandixBrand.Colors.indigoPulse],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }
}

/// Calm, minimalist SPANDIX idle view displayed in the closed notch or Dynamic
/// Island pill when nothing is playing, keeping the hardware camera cutout clear.
struct SpandixIdleClosedView: View {
    let style: ClosedIdleStyle
    let closedNotchWidth: CGFloat
    let closedHeight: CGFloat
    let isHovering: Bool
    let isDynamicIslandMode: Bool
    let hasPhysicalNotch: Bool
    let batteryLevel: Int
    let isCharging: Bool
    let isLowPowerMode: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulsePhase = false

    private static let clockFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm"
        return formatter
    }()

    private var batteryTint: Color {
        if isCharging { return .green }
        if isLowPowerMode { return .yellow }
        if batteryLevel <= 20 { return .red }
        return SpandixBrand.Colors.softWhite.opacity(0.88)
    }

    private var centerSpacerWidth: CGFloat {
        if isDynamicIslandMode && !hasPhysicalNotch {
            return max(18, min(42, closedNotchWidth - 110))
        }
        return max(76, closedNotchWidth - 16)
    }

    private var rowHeight: CGFloat {
        max(24, closedHeight + (isHovering ? 6 : 0))
    }

    var body: some View {
        HStack(spacing: 8) {
            leadingWing
                .frame(minWidth: 34, alignment: .leading)

            Rectangle()
                .fill(.clear)
                .frame(width: centerSpacerWidth, height: rowHeight)

            trailingWing
                .frame(minWidth: 46, alignment: .trailing)
        }
        .padding(.horizontal, 6)
        .frame(height: rowHeight, alignment: .center)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                pulsePhase = true
            }
        }
    }

    private var leadingWing: some View {
        HStack(spacing: 4) {
            SpandixMarkView(size: min(17, max(13, closedHeight * 0.48)))
                .scaleEffect(reduceMotion ? 1.0 : (isHovering ? 1.08 : (pulsePhase ? 1.04 : 0.96)))
                .opacity(isHovering ? 1.0 : (pulsePhase ? 0.98 : 0.84))
                .shadow(
                    color: SpandixBrand.Colors.electricBlue.opacity(isHovering ? 0.55 : 0.25),
                    radius: isHovering ? 5 : 2
                )
        }
    }

    @ViewBuilder
    private var trailingWing: some View {
        switch style {
        case .timeAndBattery:
            HStack(spacing: 5) {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(Self.clockFormatter.string(from: context.date))
                        .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(SpandixBrand.Colors.softWhite.opacity(0.92))
                }
                compactBatteryBadge
            }
        default:
            HStack(spacing: 5) {
                SpandixAmbientBars(isActive: isHovering, reduceMotion: reduceMotion)
                compactBatteryBadge
            }
        }
    }

    private var compactBatteryBadge: some View {
        HStack(spacing: 2) {
            if isCharging {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(.green)
            }
            Text("\(max(0, min(100, batteryLevel)))%")
                .font(.system(size: 10, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(batteryTint)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 2)
        .background(
            Capsule(style: .continuous)
                .fill(Color.white.opacity(isHovering ? 0.14 : 0.08))
        )
    }
}

private struct SpandixAmbientBars: View {
    let isActive: Bool
    let reduceMotion: Bool

    @State private var animate = false

    private let baseHeights: [CGFloat] = [5, 10, 6]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { index in
                let targetHeight = reduceMotion
                    ? baseHeights[index]
                    : (animate ? (index == 1 ? 6 : 11) : baseHeights[index])
                Capsule(style: .continuous)
                    .fill(index == 1 ? SpandixBrand.Colors.electricBlue : SpandixBrand.Colors.indigoPulse.opacity(0.85))
                    .frame(width: 2.2, height: targetHeight)
                    .animation(
                        reduceMotion
                            ? nil
                            : .easeInOut(duration: 1.15 + Double(index) * 0.22)
                                .repeatForever(autoreverses: true),
                        value: animate
                    )
            }
        }
        .opacity(isActive ? 1.0 : 0.8)
        .frame(height: 12)
        .onAppear {
            guard !reduceMotion else { return }
            animate = true
        }
    }
}
