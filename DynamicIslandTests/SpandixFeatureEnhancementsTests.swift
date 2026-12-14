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

import XCTest
@testable import SPANDIX

final class SpandixFeatureEnhancementsTests: XCTestCase {

    func testCleanSearchTitleStripsSoundtrackAndTruncatedSuffixes() {
        XCTAssertEqual(
            LyricsSearchResults.cleanSearchTitle("Sukraram Mahalkshmi (Original Motion Picture Soundtrack)"),
            "Sukraram Mahalkshmi"
        )
        XCTAssertEqual(
            LyricsSearchResults.cleanSearchTitle("Sukraram Mahalkshmi (Origir"),
            "Sukraram Mahalkshmi"
        )
        XCTAssertEqual(
            LyricsSearchResults.cleanSearchTitle("Diviki Diviki | Full Song [4K Video] (Telugu)"),
            "Diviki Diviki"
        )
        XCTAssertEqual(
            LyricsSearchResults.cleanSearchTitle("Midnight City (feat. M83 Crew) - Official Video"),
            "Midnight City"
        )
        XCTAssertEqual(
            LyricsSearchResults.cleanSearchTitle("Arjun (From \"Vrushakarma\")"),
            "Arjun"
        )
    }

    func testCleanSearchArtistStripsYouTubeTopicAndCollaborators() {
        XCTAssertEqual(LyricsSearchResults.cleanSearchArtist("Varam - Topic"), "Varam")
        XCTAssertEqual(LyricsSearchResults.cleanSearchArtist("Anirudh, Sid Sriram"), "Anirudh")
        XCTAssertEqual(LyricsSearchResults.cleanSearchArtist("  Daft Punk  "), "Daft Punk")
        XCTAssertEqual(
            LyricsSearchResults.artistCandidates(from: "Harish Loknath & Pranav Chaganty"),
            ["Harish Loknath", "Pranav Chaganty", "Harish Loknath & Pranav Chaganty"]
        )
    }

    func testDropRouterWebURLSanitization() {
        XCTAssertEqual(
            SpandixDropRouter.sanitizedWebURL(from: " https://github.com/balavardhanthota/SPANDIX ")?.absoluteString,
            "https://github.com/balavardhanthota/SPANDIX"
        )
        XCTAssertNil(SpandixDropRouter.sanitizedWebURL(from: "javascript:alert(1)"))
        XCTAssertNil(SpandixDropRouter.sanitizedWebURL(from: "not a url"))
    }

    func testMeetingHelperExtractsConferenceLinkAndRelativeCountdown() {
        let calendar = CalendarModel(
            accountName: "Local",
            id: "work",
            title: "Work",
            color: .systemBlue,
            isSubscribed: false,
            isReminder: false
        )
        let now = Date(timeIntervalSince1970: 10_000)
        let event = EventModel(
            id: "evt-1",
            start: now.addingTimeInterval(15 * 60),
            end: now.addingTimeInterval(45 * 60),
            title: "Design Sync",
            location: "Join via https://meet.google.com/abc-defg-hij",
            notes: nil,
            url: nil,
            isAllDay: false,
            type: .event(.accepted),
            calendar: calendar,
            participants: [],
            timeZone: .current,
            hasRecurrenceRules: false,
            priority: nil,
            conferenceURL: nil
        )

        XCTAssertEqual(
            SpandixMeetingHelper.extractMeetingURL(from: event)?.absoluteString,
            "https://meet.google.com/abc-defg-hij"
        )
        XCTAssertEqual(
            SpandixMeetingHelper.relativeScheduleLabel(start: event.start, end: event.end, now: now),
            "In 15m"
        )
        XCTAssertEqual(
            SpandixMeetingHelper.relativeScheduleLabel(start: now.addingTimeInterval(-60), end: now.addingTimeInterval(1200), now: now),
            "Now • 20m left"
        )
    }

    func testPlaybackHandoffTrackerPausesPreviousPlayerOnSwitch() {
        var tracker = PlaybackHandoffTracker(cooldown: 2.5)
        let t0 = Date(timeIntervalSince1970: 1000)

        XCTAssertNil(tracker.evaluate(bundleIdentifier: "com.apple.Music", isPlaying: true, autoPauseEnabled: true, now: t0))
        XCTAssertNil(tracker.evaluate(bundleIdentifier: "com.apple.Music", isPlaying: true, autoPauseEnabled: true, now: t0.addingTimeInterval(1)))

        let paused = tracker.evaluate(
            bundleIdentifier: "com.spotify.client",
            isPlaying: true,
            autoPauseEnabled: true,
            now: t0.addingTimeInterval(2)
        )
        XCTAssertEqual(paused, "com.apple.Music")

        // Switching back immediately within cooldown should not bounce back and pause Spotify again
        let withinCooldown = tracker.evaluate(
            bundleIdentifier: "com.apple.Music",
            isPlaying: true,
            autoPauseEnabled: true,
            now: t0.addingTimeInterval(3)
        )
        XCTAssertEqual(withinCooldown, "com.spotify.client")
    }

    func testPlaybackHandoffTrackerRespectsDisabledSetting() {
        var tracker = PlaybackHandoffTracker(cooldown: 2.5)
        let t0 = Date(timeIntervalSince1970: 1000)

        XCTAssertNil(tracker.evaluate(bundleIdentifier: "com.apple.Music", isPlaying: true, autoPauseEnabled: false, now: t0))
        XCTAssertNil(tracker.evaluate(bundleIdentifier: "com.spotify.client", isPlaying: true, autoPauseEnabled: false, now: t0.addingTimeInterval(5)))
    }

    func testInlineHUDContainerWidthPreventsPercentageClipping() {
        let standard = InlineHUD.requiredContainerWidth(
            for: .volume,
            value: 0.63,
            icon: "",
            closedNotchWidth: 185,
            gestureProgress: 0,
            minimalistic: false
        )
        let minimalistic = InlineHUD.requiredContainerWidth(
            for: .volume,
            value: 1.0,
            icon: "",
            closedNotchWidth: 215,
            gestureProgress: 0,
            minimalistic: true
        )

        XCTAssertGreaterThanOrEqual(standard, 185 + 200)
        XCTAssertGreaterThanOrEqual(minimalistic, 215 + 200)
    }

    func testFavoriteContactActionURLsAndInitials() {
        let contact = SpandixFavoriteContact(name: "Alex Mercer", handle: " +1 555-0199 ", relationLabel: "Home")
        XCTAssertEqual(contact.initials, "AM")
        XCTAssertEqual(contact.actionURL(for: .call)?.absoluteString, "tel:+1555-0199")
        XCTAssertEqual(contact.actionURL(for: .faceTime)?.absoluteString, "facetime:+1555-0199")
        XCTAssertEqual(contact.actionURL(for: .message)?.absoluteString, "sms:+1555-0199")
        XCTAssertEqual(contact.actionURL(for: .findMy)?.absoluteString, "findmy://")
    }

    func testAccessibilityBuildPromptTokenIsNonEmpty() {
        let token = AccessibilityPermissionStore.currentBuildPromptToken()
        XCTAssertFalse(token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    func testQuickNoteAndTaskModelsAndAllHubModesPresent() {
        let note = SpandixQuickNote(title: "Standup", body: "Share release status", isPinned: true)
        XCTAssertEqual(note.title, "Standup")
        XCTAssertTrue(note.isPinned)

        var task = SpandixQuickTask(title: "Review PR")
        XCTAssertFalse(task.isCompleted)
        task.isCompleted.toggle()
        XCTAssertTrue(task.isCompleted)

        let expectedModes: Set<SpandixHomeHubMode> = [
            .calendar, .meetings, .notes, .tasks, .apps, .photos, .shortcuts, .contacts, .dropZone
        ]
        XCTAssertEqual(Set(SpandixHomeHubMode.allCases), expectedModes)
    }
}
