/*
 * Atoll (DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 */

import XCTest
@testable import SPANDIX

/// The adapter's diff updates omit what has not changed, so "absent" and
/// "present but null" mean different things for the playback position. Optional
/// decoding renders both as nil, so the distinction is pinned here.
final class NowPlayingPayloadTests: XCTestCase {

    private func decode(_ json: String) throws -> NowPlayingPayload {
        try JSONDecoder().decode(NowPlayingPayload.self, from: Data(json.utf8))
    }

    func testAnOmittedPositionIsNotTreatedAsCleared() throws {
        let payload = try decode(#"{"title":"a"}"#)

        XCTAssertNil(payload.resolvedElapsedTime)
        XCTAssertFalse(payload.clearsElapsedTime)
    }

    func testANullPositionIsTreatedAsCleared() throws {
        let payload = try decode(#"{"elapsedTime":null}"#)

        XCTAssertNil(payload.resolvedElapsedTime)
        XCTAssertTrue(payload.clearsElapsedTime)
    }

    func testANullMicrosecondPositionIsTreatedAsCleared() throws {
        let payload = try decode(#"{"elapsedTimeMicros":null}"#)

        XCTAssertTrue(payload.clearsElapsedTime)
    }

    func testAPositionThatIsActuallyPresentIsNotCleared() throws {
        let payload = try decode(#"{"elapsedTime":12.5}"#)

        XCTAssertEqual(payload.resolvedElapsedTime ?? 0, 12.5, accuracy: 0.0001)
        XCTAssertFalse(payload.clearsElapsedTime)
    }

    func testMicrosecondValuesWinOverTheSecondsForms() throws {
        let payload = try decode(#"{"elapsedTime":9,"elapsedTimeMicros":9720000,"duration":100,"durationMicros":379226000}"#)

        XCTAssertEqual(payload.resolvedElapsedTime ?? 0, 9.72, accuracy: 0.0001)
        XCTAssertEqual(payload.resolvedDuration ?? 0, 379.226, accuracy: 0.0001)
    }

    func testTheMicrosecondAnchorKeepsItsSubSecondPart() throws {
        // The string form is formatted to whole seconds, so preferring it would
        // put the anchor up to a second early and bias playback estimates ahead.
        let payload = try decode(
            #"{"timestamp":"2026-08-21T14:00:13Z","timestampEpochMicros":1787320813448212}"#
        )

        XCTAssertEqual(
            payload.resolvedTimestamp?.timeIntervalSince1970 ?? 0,
            1787320813.448212,
            accuracy: 0.0001
        )
    }

    func testTheStringAnchorIsUsedWhenTheAdapterIgnoresMicros() throws {
        let payload = try decode(#"{"timestamp":"2026-08-21T14:00:13Z"}"#)

        XCTAssertEqual(
            payload.resolvedTimestamp?.timeIntervalSince1970 ?? 0,
            1787320813,
            accuracy: 0.0001
        )
    }

    func testSpotifyAdvertisementURIIsRecognized() {
        var state = PlaybackState(bundleIdentifier: SpotifyController.bundleIdentifier)
        state.contentIdentifier = "spotify:ad:campaign-123"
        state.title = "Sponsored message"
        state.duration = 30

        XCTAssertTrue(MusicManager.isLikelyAdvertisement(state))
    }

    func testRegularShortSpotifyTrackIsNotRecognizedAsAdvertisement() {
        var state = PlaybackState(bundleIdentifier: SpotifyController.bundleIdentifier)
        state.contentIdentifier = "spotify:track:123"
        state.title = "Short song"
        state.artist = "Artist"
        state.album = "Album"
        state.duration = 45

        XCTAssertFalse(MusicManager.isLikelyAdvertisement(state))
    }

    func testAdvertisementHeuristicDoesNotApplyToOtherSources() {
        var state = PlaybackState(bundleIdentifier: "com.apple.Music")
        state.contentIdentifier = "spotify:ad:campaign-123"
        state.title = "Sponsored message"
        state.duration = 30

        XCTAssertFalse(MusicManager.isLikelyAdvertisement(state))
    }

    func testNowPlayingFilterIgnoresNotificationsCallsAndShortBrowserChimes() {
        XCTAssertTrue(NowPlayingFilter.shouldIgnore(
            bundleIdentifier: "com.apple.notificationcenterui",
            title: "Banner",
            artist: "",
            album: "",
            duration: 2
        ))
        XCTAssertTrue(NowPlayingFilter.shouldIgnore(
            bundleIdentifier: "com.apple.mobilephone",
            title: "Ringtone",
            artist: "",
            album: "",
            duration: 18
        ))
        XCTAssertTrue(NowPlayingFilter.shouldIgnore(
            bundleIdentifier: "net.whatsapp.WhatsApp",
            title: "Incoming call",
            artist: "",
            album: "",
            duration: 10
        ))
        XCTAssertTrue(NowPlayingFilter.shouldIgnore(
            bundleIdentifier: "com.google.Chrome",
            title: "Gmail",
            artist: "",
            album: "",
            duration: 3
        ))
        XCTAssertTrue(NowPlayingFilter.shouldIgnore(
            bundleIdentifier: "com.google.Chrome",
            title: "New Notification",
            artist: "",
            album: "",
            duration: 0
        ))
        XCTAssertTrue(NowPlayingFilter.shouldIgnore(
            bundleIdentifier: "net.whatsapp.WhatsApp.ServiceExtension",
            title: "Alert",
            artist: "",
            album: "",
            duration: 0
        ))
        XCTAssertTrue(NowPlayingFilter.shouldIgnore(
            bundleIdentifier: "com.google.antigravity.helper",
            title: "Ping",
            artist: "",
            album: "",
            duration: 0
        ))
        XCTAssertTrue(NowPlayingFilter.shouldIgnore(
            bundleIdentifier: "com.apple.Safari",
            title: "",
            artist: "",
            album: "",
            duration: 0,
            isPlaying: true
        ))
    }

    func testNowPlayingFilterPreservesDedicatedPlayersAndRealBrowserMusic() {
        XCTAssertFalse(NowPlayingFilter.shouldIgnore(
            bundleIdentifier: "com.apple.Music",
            title: "Intro",
            artist: "Artist",
            album: "Album",
            duration: 5
        ))
        XCTAssertFalse(NowPlayingFilter.shouldIgnore(
            bundleIdentifier: "com.spotify.client",
            title: "Interlude",
            artist: "Artist",
            album: "",
            duration: 12
        ))
        XCTAssertFalse(NowPlayingFilter.shouldIgnore(
            bundleIdentifier: "com.google.Chrome",
            title: "Cheppalni Undhi",
            artist: "S.P. Charan",
            album: "",
            duration: 245
        ))
        XCTAssertFalse(NowPlayingFilter.shouldIgnore(
            bundleIdentifier: "com.apple.notificationcenterui",
            title: "Chime",
            artist: "",
            album: "",
            duration: 2,
            filterEnabled: false
        ))
    }
}
