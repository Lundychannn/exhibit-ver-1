import SwiftData
import XCTest
@testable import ExhibitionApp

@MainActor
final class BackfillTests: XCTestCase {
    func testGroupingUsesCalendarDayInSuppliedTimeZone() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(
            TimeZone(identifier: "America/Los_Angeles")
        )
        let first = try XCTUnwrap(
            ISO8601DateFormatter().date(from: "2026-07-02T06:15:00Z")
        )
        let second = try XCTUnwrap(
            ISO8601DateFormatter().date(from: "2026-07-02T06:55:00Z")
        )
        let nextLocalDay = try XCTUnwrap(
            ISO8601DateFormatter().date(from: "2026-07-02T07:05:00Z")
        )

        let groups = BackfillPhotoGrouper.groups(
            from: [
                asset("second", date: second),
                asset("next-day", date: nextLocalDay),
                asset("first", date: first),
                asset("undated", date: nil),
            ],
            calendar: calendar
        )

        XCTAssertEqual(groups.count, 2)
        XCTAssertEqual(groups.map(\.assets.count), [2, 1])
        XCTAssertEqual(
            groups[0].assets.map(\.localIdentifier),
            ["first", "second"]
        )
        XCTAssertEqual(
            calendar.component(.day, from: groups[0].day),
            1
        )
        XCTAssertEqual(
            calendar.component(.day, from: groups[1].day),
            2
        )
    }

    func testGroupMappingChoosesCompleteOnlyWhenRequiredFieldsArePresent() {
        let complete = BackfillGroupDraft(
            title: "Light in Motion",
            venueName: "City Museum"
        )
        let missingTitle = BackfillGroupDraft(
            title: "  ",
            venueName: "City Museum"
        )
        let missingVenue = BackfillGroupDraft(
            title: "Light in Motion",
            venueName: ""
        )

        XCTAssertEqual(
            BackfillGroupCreationMapper.ingestionState(for: complete),
            .complete
        )
        XCTAssertEqual(
            BackfillGroupCreationMapper.ingestionState(for: missingTitle),
            .needsReview
        )
        XCTAssertEqual(
            BackfillGroupCreationMapper.ingestionState(for: missingVenue),
            .needsReview
        )
    }

    func testBlankTitleGroupPersistsAsNeedsReviewThroughCreationService() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 60 * 60)!
        let capturedAt = try XCTUnwrap(
            ISO8601DateFormatter().date(from: "2026-07-18T04:00:00Z")
        )
        let group = try XCTUnwrap(
            BackfillPhotoGrouper.groups(
                from: [
                    asset("backfill-2", date: capturedAt.addingTimeInterval(60)),
                    asset("backfill-1", date: capturedAt),
                ],
                calendar: calendar
            ).first
        )
        let draft = BackfillGroupDraft(
            title: "",
            venueName: "Archive Museum"
        )
        let ingestionState = BackfillGroupCreationMapper.ingestionState(
            for: draft
        )
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext

        let record = try ExhibitionCreationService(
            context: context,
            seedGenerator: { 818 }
        ).save(
            BackfillGroupCreationMapper.input(for: group, draft: draft),
            ingestionState: ingestionState
        )
        let needsReviewRawValue = IngestionState.needsReview.rawValue
        let queue = try context.fetch(
            FetchDescriptor<ExhibitionRecord>(
                predicate: #Predicate {
                    $0.ingestionStateRawValue == needsReviewRawValue
                }
            )
        )

        XCTAssertEqual(record.ingestionState, .needsReview)
        XCTAssertEqual(record.visitDate, calendar.startOfDay(for: capturedAt))
        XCTAssertEqual(record.photos.map(\.sortOrder).sorted(), [0, 1])
        XCTAssertEqual(record.generatedCover?.seed, 818)
        XCTAssertEqual(record.venue?.canonicalName, "Archive Museum")
        XCTAssertEqual(queue.map(\.id), [record.id])
    }

    func testOnboardingFlagStopsAutomaticOfferWithoutRemovingPermanentEntry() throws {
        let suiteName = "BackfillTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertTrue(
            BackfillOnboardingPreference.shouldOffer(
                recordCount: 0,
                didRespond: BackfillOnboardingPreference.hasResponded(in: defaults),
                authorization: .full
            )
        )

        BackfillOnboardingPreference.markResponded(in: defaults)

        XCTAssertTrue(BackfillOnboardingPreference.hasResponded(in: defaults))
        XCTAssertFalse(
            BackfillOnboardingPreference.shouldOffer(
                recordCount: 0,
                didRespond: true,
                authorization: .full
            )
        )
        XCTAssertTrue(BackfillEntryPolicy.isVisible(for: .full))
    }

    func testDeniedEntryIsHiddenAndLimitedEntryKeepsManagementPath() {
        XCTAssertFalse(BackfillEntryPolicy.isVisible(for: .denied))
        XCTAssertTrue(BackfillEntryPolicy.isVisible(for: .notDetermined))
        XCTAssertTrue(BackfillEntryPolicy.isVisible(for: .limited))
        XCTAssertTrue(
            BackfillEntryPolicy.showsLimitedLibraryManagement(for: .limited)
        )
        XCTAssertFalse(
            BackfillEntryPolicy.showsLimitedLibraryManagement(for: .full)
        )
        XCTAssertFalse(
            BackfillOnboardingPreference.shouldOffer(
                recordCount: 0,
                didRespond: false,
                authorization: .denied
            )
        )
    }

    private func asset(_ identifier: String, date: Date?) -> PhotoAssetMetadata {
        PhotoAssetMetadata(
            localIdentifier: identifier,
            creationDate: date,
            pixelWidth: 1200,
            pixelHeight: 800
        )
    }
}
