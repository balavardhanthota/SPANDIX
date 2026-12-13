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
