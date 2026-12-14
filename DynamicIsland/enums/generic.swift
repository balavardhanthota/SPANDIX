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

import Foundation
import Defaults
import CoreGraphics

public enum Style {
    case notch
    case floating
}

/// Controls how SPANDIX renders on external / non-notched displays (and notched displays when pill override is enabled).
/// - `notch`: Standard notch shape (concave top corners blending into the screen edge).
/// - `dynamicIsland`: Floating pill with continuously rounded corners, inspired by iPhone's Dynamic Island.
enum ExternalDisplayStyle: String, CaseIterable, Defaults.Serializable, Identifiable {
    case notch = "Standard Notch"
    case dynamicIsland = "Dynamic Island"

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .notch:
            return String(localized: "Standard Notch")
        case .dynamicIsland:
            return String(localized: "Dynamic Island Pill")
        }
    }

    var description: String {
        switch self {
        case .notch:
            return String(localized: "Classic notch cutout attached to the top screen edge with curved corners")
        case .dynamicIsland:
            return String(localized: "Floating pill with continuous rounded corners, like iPhone's Dynamic Island")
        }
    }
}

/// Two pill style options when using Dynamic Island mode.
enum DynamicIslandPillStyle: String, CaseIterable, Defaults.Serializable, Identifiable {
    case iphone = "iphone"
    case classic = "classic"

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .iphone:
            return String(localized: "iPhone Pill")
        case .classic:
            return String(localized: "Classic Dynamic Island")
        }
    }

    var description: String {
        switch self {
        case .iphone:
            return String(localized: "True floating iPhone-style capsule with deeper curved corners and subtle top detachment.")
        case .classic:
            return String(localized: "Balanced pill with moderate corner curvature and tighter top margin.")
        }
    }
}

/// Visual styles for notch and pill edge lighting.
enum EdgeLightStyle: String, CaseIterable, Defaults.Serializable, Identifiable {
    case spandix = "spandix"
    case accent = "accent"
    case music = "music"
    case spectrum = "spectrum"

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .spandix:
            return String(localized: "SPANDIX Glow")
        case .accent:
            return String(localized: "System Accent")
        case .music:
            return String(localized: "Dynamic Media")
        case .spectrum:
            return String(localized: "Spectrum")
        }
    }
}

/// Masking modes applied to Liquid Glass on the notch and Dynamic Island pill.
enum NotchGlassMaskMode: String, CaseIterable, Defaults.Serializable, Identifiable {
    case legibilityVignette = "legibilityVignette"
    case cleanCurve = "cleanCurve"
    case spandixTint = "spandixTint"

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .legibilityVignette:
            return String(localized: "Dark Legibility Mask")
        case .cleanCurve:
            return String(localized: "Clean Glass Curve")
        case .spandixTint:
            return String(localized: "SPANDIX Aurora Mask")
        }
    }

    var description: String {
        switch self {
        case .legibilityVignette:
            return String(localized: "Masks the glass contour with a soft contrast veil so icons and text stay crisp over bright wallpapers.")
        case .cleanCurve:
            return String(localized: "Pure curved Liquid Glass silhouette with minimal darkening.")
        case .spandixTint:
            return String(localized: "Blends a subtle SPANDIX deep-charcoal and electric-blue tint into the glass mask.")
        }
    }
}

/// Idle display modes shown in the closed notch or Dynamic Island pill when no
/// live activity or playback is active.
enum ClosedIdleStyle: String, CaseIterable, Defaults.Serializable, Identifiable {
    case spandixPulse = "spandixPulse"
    case lastPlayed = "lastPlayed"
    case timeAndBattery = "timeAndBattery"
    case customAnimation = "customAnimation"
    case hidden = "hidden"

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .spandixPulse:
            return String(localized: "SPANDIX Pulse")
        case .lastPlayed:
            return String(localized: "Last Played & Play")
        case .timeAndBattery:
            return String(localized: "Date, Time & Battery")
        case .customAnimation:
            return String(localized: "Idle Animation")
        case .hidden:
            return String(localized: "Blank")
        }
    }

    var description: String {
        switch self {
        case .spandixPulse:
            return String(localized: "Signature SPANDIX emblem, date/time, ambient wave, and battery status beside the notch or inside the pill.")
        case .lastPlayed:
            return String(localized: "Shows your last played track with a direct Play button right inside the closed pill/notch.")
        case .timeAndBattery:
            return String(localized: "Clean live date, clock, and battery percentage flanking the SPANDIX mark.")
        case .customAnimation:
            return String(localized: "Displays your chosen custom Lottie idle animation beside the notch.")
        case .hidden:
            return String(localized: "Keeps the closed notch minimal with no idle indicator.")
        }
    }
}

public enum ContentType: Int, Codable, Hashable, Equatable {
    case normal
    case menu
    case settings
}

public enum NotchState {
    case closed
    case open
}

public enum NotchViews {
    case home
    case shelf
    case timer
    case stats
    case llmUsage
    case colorPicker
    case notes
    case clipboard
    case terminal
    case extensionExperience
}

enum NotesLayoutState: Equatable {
    case list
    case split
    case editor

    var preferredHeight: CGFloat {
        switch self {
        case .list:
            return 240
        case .split:
            return 260
        case .editor:
            return 320
        }
    }
}

enum SettingsEnum {
    case general
    case about
    case charge
    case download
    case mediaPlayback
    case hud
    case shelf
    case extensions
}

enum DownloadIndicatorStyle: String, Defaults.Serializable {
    case progress = "Progress"
    case percentage = "Percentage"
    case circle = "Circle"
    
    var localizedName: String {
        switch self {
            case .progress:
                return String(localized: "Progress")
            case .percentage:
                return String(localized: "Percentage")
            case .circle:
                return String(localized: "Circle")
        }
    }
}

enum DownloadIconStyle: String, Defaults.Serializable {
    case onlyAppIcon = "Only app icon"
    case onlyIcon = "Only download icon"
    case iconAndAppIcon = "Icon and app icon"
}

enum MirrorShapeEnum: String, Defaults.Serializable {
    case rectangle = "Rectangular"
    case circle = "Circular"
}

enum WindowHeightMode: String, Defaults.Serializable {
    case matchMenuBar = "Match menubar height"
    case matchRealNotchSize = "Match real notch height"
    case custom = "Custom height"
}

enum SliderColorEnum: String, CaseIterable, Defaults.Serializable {
    case white = "White"
    case albumArt = "Match album art"
    case accent = "Accent color"
    
    var localizedName: String {
        switch self {
            case .white:
                return String(localized: "White")
            case .albumArt:
                return String(localized: "Match album art")
            case .accent:
                return String(localized: "Accent color")
        }
    }
}

enum LockScreenGlassStyle: String, CaseIterable, Defaults.Serializable, Identifiable {
    case liquid = "Liquid Glass"
    case frosted = "Frosted Glass"
    
    var id: String { rawValue }
    
    var localizedName: String {
        switch self {
        case .liquid:
            return String(localized: "Liquid Glass")
        case .frosted:
            return String(localized: "Frosted Glass")
        }
    }
}

enum LockScreenGlassCustomizationMode: String, CaseIterable, Defaults.Serializable, Identifiable {
    case standard = "Standard"
    case customLiquid = "Custom Liquid"

    var id: String { rawValue }

    var allowsVariantSelection: Bool {
        self == .customLiquid
    }
    
    var localizedName: String {
        switch self {
            case .standard:
                return String(localized: "Standard")
            case .customLiquid:
                return String(localized: "Custom Liquid")
        }
    }
}

enum LockScreenTimerSurfaceMode: String, CaseIterable, Defaults.Serializable, Identifiable {
    case classic = "Classic"
    case glass = "Glass"

    var id: String { rawValue }
    
    var localizedName: String {
        switch self {
        case .classic:
            return String(localized: "Classic")
        case .glass:
            return String(localized: "Glass")
        }
    }
}

enum LockScreenWeatherWidgetStyle: String, CaseIterable, Defaults.Serializable, Identifiable {
    case inline = "Inline"
    case circular = "Circular"

    var id: String { rawValue }
    
    var localizedName: String {
        switch self {
        case .inline:
            return String(localized: "Inline")
        case .circular:
            return String(localized: "Circular")
        }
    }
}

enum LockScreenWeatherProviderSource: String, CaseIterable, Defaults.Serializable, Identifiable {
    case wttr = "wttr.in"
    case openMeteo = "Open Meteo"

    var id: String { rawValue }

    var displayName: String { rawValue }

    var supportsAirQuality: Bool {
        switch self {
        case .wttr:
            return false
        case .openMeteo:
            return true
        }
    }
}

enum LockScreenWeatherTemperatureUnit: String, CaseIterable, Defaults.Serializable, Identifiable {
    case celsius = "Celsius"
    case fahrenheit = "Fahrenheit"

    var id: String { rawValue }

    /// What macOS itself would show.
    ///
    /// The Temperature control in Language & Region is set independently of the
    /// measurement system, so this has to read the temperature preference rather
    /// than infer it: a US-region Mac can be set to Celsius and a metric one to
    /// Fahrenheit, and both happen. `UnitTemperature(forLocale:)` reports that
    /// preference; deriving it from a formatted measurement follows the
    /// measurement system instead and gets both of those cases backwards.
    ///
    /// Used only as the initial value: once someone picks a unit, that choice
    /// is stored and this is not consulted again.
    static var matchingSystemPreference: LockScreenWeatherTemperatureUnit {
        UnitTemperature(forLocale: .current) == .fahrenheit ? .fahrenheit : .celsius
    }

    var usesMetricSystem: Bool { self == .celsius }

    var symbol: String {
        switch self {
        case .celsius: return "°C"
        case .fahrenheit: return "°F"
        }
    }

    var openMeteoTemperatureParameter: String? {
        switch self {
        case .celsius: return nil
        case .fahrenheit: return "fahrenheit"
        }
    }

    var localizedName: String {
        switch self {
        case .celsius: return String(localized: "Celsius")
        case .fahrenheit: return String(localized: "Fahrenheit")
        }
    }
}

enum LockScreenWeatherAirQualityScale: String, CaseIterable, Defaults.Serializable, Identifiable {
    case us = "U.S. AQI"
    case european = "EAQI"

    var id: String { rawValue }

    var displayName: String { rawValue }

    var compactLabel: String {
        switch self {
        case .us:
            return String(localized: "AQI")
        case .european:
            return String(localized: "EAQI")
        }
    }

    var accessibilityLabel: String {
        switch self {
        case .us:
            return String(localized: "AQI")
        case .european:
            return String(localized: "EAQI")
        }
    }

    var queryParameter: String {
        switch self {
        case .us:
            return "us_aqi"
        case .european:
            return "european_aqi"
        }
    }

    var gaugeRange: ClosedRange<Double> {
        switch self {
        case .us:
            return 0...500
        case .european:
            return 0...120
        }
    }
}

enum LockScreenReminderChipStyle: String, CaseIterable, Defaults.Serializable, Identifiable {
    case eventColor = "Event color"
    case monochrome = "White"

    var id: String { rawValue }
    
    var localizedName: String {
            switch self {
            case .eventColor:
                return String(localized: "Event color")
            case .monochrome:
                return String(localized: "White")
            }
        }
}

/// Glyph contrast for lock-screen widgets sitting on the wallpaper.
/// Dark = light glyphs (default). Light = dark glyphs for bright wallpapers.
enum LockScreenWidgetAppearance: String, CaseIterable, Defaults.Serializable, Identifiable {
    case dark = "Dark"
    case light = "Light"

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .dark:
            return String(localized: "Dark")
        case .light:
            return String(localized: "Light")
        }
    }

    /// When true, widgets use light (white) glyphs.
    var usesLightGlyphs: Bool { self == .dark }
}

enum TimerInputStyle: String, CaseIterable, Defaults.Serializable, Identifiable {
    case ruler = "Ruler"
    case manual = "Manual"
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .ruler: return String(localized: "Ruler")
        case .manual: return String(localized: "Manual")
        }
    }
}
