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

import XCTest
@testable import SPANDIX

final class CallMonitorParserTests: XCTestCase {
    func testParsesIncomingCallNameNumberAndActions() {
        let texts = [
            "FaceTime",
            "Bala Thota",
            "+1 (555) 234-5678",
            "Incoming Audio Call"
        ]

        let info = CallMonitorParser.parseCallerDetails(
            from: texts,
            hasAnswerAction: true,
            hasHangUpAction: true,
            sourceAppName: "Phone"
        )

        XCTAssertNotNil(info)
        XCTAssertEqual(info?.callerName, "Bala Thota")
        XCTAssertEqual(info?.phoneNumber, "+1 (555) 234-5678")
        XCTAssertEqual(info?.isIncoming, true)
        XCTAssertEqual(info?.canAnswer, true)
        XCTAssertEqual(info?.canHangUp, true)
    }

    func testParsesUnknownCallerWithMobileNumberOnly() {
        let info = CallMonitorParser.parseCallerDetails(
            from: ["iPhone Cellular Call", "9876543210", "Incoming Call"],
            hasAnswerAction: true,
            hasHangUpAction: true
        )

        XCTAssertNotNil(info)
        XCTAssertEqual(info?.callerName, "9876543210")
        XCTAssertEqual(info?.phoneNumber, "9876543210")
    }

    func testIgnoresNonCallNotificationBanner() {
        let info = CallMonitorParser.parseCallerDetails(
            from: ["Messages", "Hey, are you free?", "Reply"],
            hasAnswerAction: false,
            hasHangUpAction: true
        )

        XCTAssertNil(info)
    }

    func testClassifiesLiftAndHangUpButtons() {
        XCTAssertEqual(CallMonitorParser.classifyButtonAction(title: "Accept", description: nil), .answer)
        XCTAssertEqual(CallMonitorParser.classifyButtonAction(title: nil, description: "Answer Call"), .answer)
        XCTAssertEqual(CallMonitorParser.classifyButtonAction(title: "Decline", description: nil), .hangUp)
        XCTAssertEqual(CallMonitorParser.classifyButtonAction(title: "End Call", description: nil), .hangUp)
        XCTAssertEqual(CallMonitorParser.classifyButtonAction(title: "Mute", description: nil), .mute)
        XCTAssertNil(CallMonitorParser.classifyButtonAction(title: "Reply", description: nil))
    }

    func testActiveConnectedCallParsesTalkDuration() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let info = CallMonitorParser.parseCallerDetails(
            from: ["FaceTime", "Bala Thota", "01:24"],
            hasAnswerAction: false,
            hasHangUpAction: true,
            sourceAppName: "FaceTime",
            now: now
        )

        XCTAssertNotNil(info)
        XCTAssertEqual(info?.isIncoming, false)
        XCTAssertEqual(info?.callerName, "Bala Thota")
        XCTAssertEqual(info?.connectedAt, now.addingTimeInterval(-84))
        XCTAssertEqual(CallMonitorParser.formatTalkDuration(84), "01:24")
        XCTAssertEqual(CallMonitorParser.formatTalkDuration(3665), "1:01:05")
    }

    func testParsesContinuitySummaryBannerFromYourIPhone() {
        let texts = [
            "Phone, Chintu 😍, From Your iPhone"
        ]

        let info = CallMonitorParser.parseCallerDetails(
            from: texts,
            hasAnswerAction: true,
            hasHangUpAction: true,
            sourceAppName: "Phone"
        )

        XCTAssertNotNil(info)
        XCTAssertEqual(info?.callerName, "Chintu 😍")
        XCTAssertEqual(info?.isIncoming, true)
        XCTAssertEqual(info?.canAnswer, true)
        XCTAssertEqual(info?.canHangUp, true)
        XCTAssertTrue(CallMonitorParser.containsExplicitIncomingCallSignal(in: texts))
    }

    func testClassifiesSplitAndHelpAttributedCallButtons() {
        XCTAssertEqual(
            CallMonitorParser.classifyButtonAction(title: nil, description: nil, help: "Answer Call"),
            .answer
        )
        XCTAssertEqual(
            CallMonitorParser.classifyButtonAction(title: "Name: Accept\nTarget: 1", description: nil),
            .answer
        )
        XCTAssertEqual(
            CallMonitorParser.classifyButtonAction(title: nil, description: "phone.down.fill"),
            .hangUp
        )
        XCTAssertEqual(
            CallMonitorParser.classifyButtonAction(title: "Accept Options", description: nil),
            .answer
        )
        XCTAssertEqual(
            CallMonitorParser.classifyButtonAction(title: "Decline Options", description: nil),
            .hangUp
        )
        XCTAssertEqual(
            CallMonitorParser.classifyButtonAction(title: "Mute", description: nil),
            .mute
        )
        XCTAssertEqual(
            CallMonitorParser.classifyButtonAction(title: nil, description: "video.fill"),
            .video
        )
        XCTAssertEqual(
            CallMonitorParser.classifyButtonAction(title: "Keypad", description: nil),
            .keypad
        )
        XCTAssertEqual(
            CallMonitorParser.classifyButtonAction(title: "More", description: nil),
            .more
        )
        XCTAssertFalse(CallMonitorParser.containsExplicitIncomingCallSignal(in: ["Messages", "Hello there"]))
        XCTAssertFalse(CallMonitorParser.containsExplicitIncomingCallSignal(in: ["Amma ❤️, Using Your iPhone..."]))
        XCTAssertTrue(CallMonitorParser.containsActiveContinuitySignal(in: ["Amma ❤️, Using Your iPhone..."]))
    }

    func testParsesActiveContinuityCallWithTruncatedUsingYourIPhone() {
        let info = CallMonitorParser.parseCallerDetails(
            from: ["Amma ❤️ or Amma❤️, Using Your iP..."],
            hasAnswerAction: false,
            hasHangUpAction: true,
            canMute: true,
            isMuted: false,
            canSwitchToVideo: true,
            canOpenKeypad: true,
            canOpenMore: true,
            sourceAppName: "Phone"
        )

        XCTAssertNotNil(info)
        XCTAssertEqual(info?.callerName, "Amma ❤️ or Amma❤️")
        XCTAssertEqual(info?.isIncoming, false)
        XCTAssertEqual(info?.canAnswer, false)
        XCTAssertEqual(info?.canHangUp, true)
        XCTAssertEqual(info?.canMute, true)
        XCTAssertEqual(info?.canSwitchToVideo, true)
        XCTAssertEqual(info?.canOpenMore, true)
        XCTAssertNotNil(info?.connectedAt)
    }

    func testParsesUnknownIPhoneNumberBannerWithGenericLabel() {
        let info = CallMonitorParser.parseCallerDetails(
            from: ["FaceTime Notification", "+91 91776 39649", "From Your iPhone"],
            hasAnswerAction: true,
            hasHangUpAction: true,
            sourceAppName: "Phone"
        )

        XCTAssertNotNil(info)
        XCTAssertEqual(info?.callerName, "+91 91776 39649")
        XCTAssertEqual(info?.phoneNumber, "+91 91776 39649")
        XCTAssertEqual(info?.isIncoming, true)
    }

    func testIgnoresNonCallAppleMenuBarOrControlCenterVideoItems() {
        let info = CallMonitorParser.parseCallerDetails(
            from: ["Apple", "Control Center", "Video", "Audio"],
            hasAnswerAction: false,
            hasHangUpAction: false,
            canMute: false,
            canSwitchToVideo: true,
            canOpenMore: true,
            sourceAppName: "Phone"
        )
        XCTAssertNil(info)

        let withRandomButton = CallMonitorParser.parseCallerDetails(
            from: ["Apple", "Screen Mirroring"],
            hasAnswerAction: false,
            hasHangUpAction: true,
            canSwitchToVideo: true,
            sourceAppName: "Phone"
        )
        XCTAssertNil(withRandomButton)
    }
}
