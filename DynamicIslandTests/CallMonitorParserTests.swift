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
        XCTAssertNil(CallMonitorParser.classifyButtonAction(title: "Mute", description: nil))
    }
}
