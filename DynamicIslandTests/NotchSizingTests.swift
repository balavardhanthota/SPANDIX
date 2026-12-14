/*
 * Atoll (DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 */

import Defaults
import XCTest
@testable import SPANDIX

final class NotchSizingTests: XCTestCase {
    private let base = CGSize(width: 640, height: 200)

    func testBaselineHeaderLeavesHomeHeightUnchanged() {
        let size = headerAdjustedNotchSize(
            from: base,
            isHomeTabActive: true,
            closedNotchHeight: openNotchHeaderBaselineHeight,
            isMinimalistic: false
        )
        XCTAssertEqual(size, base)
    }

    func testTallerHeaderGrowsHomeByTheDifference() {
        let size = headerAdjustedNotchSize(
            from: base,
            isHomeTabActive: true,
            closedNotchHeight: openNotchHeaderBaselineHeight + 9,
            isMinimalistic: false
        )
        XCTAssertEqual(size, CGSize(width: 640, height: 209))
    }

    func testShorterHeaderDoesNotShrinkHome() {
        let size = headerAdjustedNotchSize(
            from: base,
            isHomeTabActive: true,
            closedNotchHeight: 24,
            isMinimalistic: false
        )
        XCTAssertEqual(size, base)
    }

    func testOtherTabsAndMinimalisticAreNotAdjusted() {
        XCTAssertEqual(
            headerAdjustedNotchSize(from: base, isHomeTabActive: false, closedNotchHeight: 44, isMinimalistic: false),
            base
        )
        XCTAssertEqual(
            headerAdjustedNotchSize(from: base, isHomeTabActive: true, closedNotchHeight: 44, isMinimalistic: true),
            base
        )
    }

    private func timerTabHeight(active: Bool = false, presets: Bool, count: Int = 3, ruler: Bool = false) -> CGFloat {
        TimerTabLayout.tabHeight(
            baseHeight: base.height,
            closedNotchHeight: 32,
            isTimerActive: active,
            showsPresets: presets,
            presetCount: count,
            usesRuler: ruler
        )
    }

    func testTimerTabWithoutPresetsKeepsTheStandardHeight() {
        XCTAssertEqual(timerTabHeight(presets: false), base.height)
    }

    func testTimerTabGrowsOnlyAsFarAsItsPresetsNeed() {
        // Header 32 + chrome 36 + three 48pt rows; it used to ask for 250.
        XCTAssertEqual(timerTabHeight(presets: true, count: 3), 212)
        // One preset still leaves room for the stacked composer beside it.
        XCTAssertEqual(timerTabHeight(presets: true, count: 1), 32 + 36 + TimerTabLayout.stackedComposerHeight)
        XCTAssertEqual(timerTabHeight(presets: false, ruler: true), 32 + 36 + TimerTabLayout.stackedComposerHeight)
    }

    func testTimerTabCapsThePresetListAndDropsItWhileATimerRuns() {
        XCTAssertEqual(timerTabHeight(presets: true, count: 12), 32 + 36 + 3.5 * 48)
        XCTAssertEqual(timerTabHeight(active: true, presets: true, count: 12), base.height)
    }

    func testCurvedCornerRadiiAndPillStyleVariants() {
        XCTAssertGreaterThanOrEqual(cornerRadiusInsets.opened.bottom, 30)
        XCTAssertGreaterThanOrEqual(cornerRadiusInsets.opened.top, 24)

        let iphoneOpen = resolvedDynamicIslandPillCornerRadius(isOpen: true, closedHeight: 32, pillStyle: .iphone)
        let classicOpen = resolvedDynamicIslandPillCornerRadius(isOpen: true, closedHeight: 32, pillStyle: .classic)
        XCTAssertGreaterThan(iphoneOpen, classicOpen)

        let iphoneClosed = resolvedDynamicIslandPillCornerRadius(isOpen: false, closedHeight: 40, pillStyle: .iphone)
        XCTAssertEqual(iphoneClosed, 20)
    }

    func testPillAndEdgeLightOptionsExist() {
        XCTAssertEqual(DynamicIslandPillStyle.allCases, [.iphone, .classic])
        XCTAssertEqual(EdgeLightStyle.allCases, [.spandix, .accent, .music, .spectrum])
        XCTAssertEqual(Defaults.Keys.enableEdgeLights.name, "enableEdgeLights")
        XCTAssertEqual(Defaults.Keys.usePillOnNotchedDisplays.name, "usePillOnNotchedDisplays")
        XCTAssertEqual(Defaults.Keys.minimalisticOpenNotchWidth.name, "minimalisticOpenNotchWidth")
    }

    @MainActor
    func testMinimalisticAndStandardExpandedWidthOverrides() {
        let originalStandardWidth = Defaults[.openNotchWidth]
        let originalMinimalisticWidth = Defaults[.minimalisticOpenNotchWidth]
        defer {
            Defaults[.openNotchWidth] = originalStandardWidth
            Defaults[.minimalisticOpenNotchWidth] = originalMinimalisticWidth
        }

        let targetStandard = max(openNotchSize.width, 720)
        Defaults[.openNotchWidth] = targetStandard
        XCTAssertGreaterThanOrEqual(openNotchSize.width, 720)

        Defaults[.minimalisticOpenNotchWidth] = 0
        XCTAssertEqual(minimalisticOpenNotchSize(isDynamicIslandMode: false).width, min(420, maxAllowedNotchWidth()))
        XCTAssertEqual(minimalisticOpenNotchSize(isDynamicIslandMode: true).width, min(340, maxAllowedNotchWidth()))

        Defaults[.minimalisticOpenNotchWidth] = 540
        XCTAssertEqual(minimalisticOpenNotchSize(isDynamicIslandMode: false).width, min(540, maxAllowedNotchWidth()))
        XCTAssertEqual(minimalisticOpenNotchSize(isDynamicIslandMode: true).width, min(540, maxAllowedNotchWidth()))
    }

    func testCustomClosedNotchHeightAndPillClipboardDefault() {
        XCTAssertEqual(Defaults.Keys.clipboardDisplayMode.defaultValue, .notchTab)

        let originalHeightMode = Defaults[.notchHeightMode]
        let originalNonNotchHeightMode = Defaults[.nonNotchHeightMode]
        let originalNotchHeight = Defaults[.notchHeight]
        let originalNonNotchHeight = Defaults[.nonNotchHeight]
        defer {
            Defaults[.notchHeightMode] = originalHeightMode
            Defaults[.nonNotchHeightMode] = originalNonNotchHeightMode
            Defaults[.notchHeight] = originalNotchHeight
            Defaults[.nonNotchHeight] = originalNonNotchHeight
        }

        Defaults[.notchHeightMode] = .custom
        Defaults[.nonNotchHeightMode] = .custom
        Defaults[.notchHeight] = 28
        Defaults[.nonNotchHeight] = 28
        XCTAssertEqual(getClosedNotchSize().height, 28)
    }

    @MainActor
    func testExpandedHeightCustomization() {
        let originalOpenHeight = Defaults[.openNotchHeight]
        let originalMiniHeight = Defaults[.minimalisticOpenNotchHeight]
        defer {
            Defaults[.openNotchHeight] = originalOpenHeight
            Defaults[.minimalisticOpenNotchHeight] = originalMiniHeight
        }

        Defaults[.openNotchHeight] = 280
        XCTAssertEqual(openNotchSize.height, 280)

        Defaults[.minimalisticOpenNotchHeight] = 260
        XCTAssertEqual(minimalisticOpenNotchSize(isDynamicIslandMode: false).height, 260)
        XCTAssertEqual(minimalisticOpenNotchSize(isDynamicIslandMode: true).height, 260)
    }

    func testClosedIdleStyleAndDynamicIslandZeroTopMargin() {
        XCTAssertEqual(Defaults.Keys.closedIdleStyle.defaultValue, .spandixPulse)
        XCTAssertEqual(
            ClosedIdleStyle.allCases,
            [.spandixPulse, .lastPlayed, .timeAndBattery, .customAnimation, .hidden]
        )
        XCTAssertTrue(Defaults.Keys.dynamicIslandHugNotch.defaultValue)
        XCTAssertTrue(Defaults.Keys.enableNotchGlossy.defaultValue)
        XCTAssertTrue(Defaults.Keys.enableNotchLiquidGlass.defaultValue)
        XCTAssertEqual(Defaults.Keys.notchGlassMaskMode.defaultValue, .legibilityVignette)
        XCTAssertTrue(Defaults.Keys.idleShowDate.defaultValue)
        XCTAssertTrue(Defaults.Keys.idleShowTime.defaultValue)
        XCTAssertTrue(Defaults.Keys.idleShowBattery.defaultValue)
        XCTAssertTrue(Defaults.Keys.idleShowPlayButton.defaultValue)
        XCTAssertTrue(Defaults.Keys.lockScreenShowsGlossyRim.defaultValue)
        XCTAssertTrue(Defaults.Keys.lockScreenShowPlaybackProgress.defaultValue)

        let originalMargin = Defaults[.dynamicIslandTopMargin]
        defer { Defaults[.dynamicIslandTopMargin] = originalMargin }

        Defaults[.dynamicIslandTopMargin] = 0
        XCTAssertEqual(dynamicIslandTopOffset, 0)
    }
}
