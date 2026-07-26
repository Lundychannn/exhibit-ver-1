import SwiftData
import XCTest
@testable import ExhibitionApp

@MainActor
final class NeedsReviewQueueTests: XCTestCase {
    func testCompletingDraftTransitionsStateAndEntersStatistics() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let service = ExhibitionCreationService(
            context: context,
            now: { self.date(2026, 7, 26) },
            seedGenerator: { 1_313 }
        )
        let draft = try service.save(
            ExhibitionCreationInput(
                visitDate: date(2026, 7, 25),
                status: .visited,
                venueName: "Draft Museum"
            ),
            ingestionState: .needsReview
        )

        XCTAssertTrue(
            ExhibitionStatisticsQuery.annualCounts(
                records: [draft],
                calendar: calendar
            ).isEmpty
        )

        try service.update(
            draft,
            with: ExhibitionCreationInput(
                title: "Completed Exhibition",
                visitDate: date(2026, 7, 25),
                status: .visited,
                venueName: "Draft Museum"
            ),
            ingestionState: .complete
        )

        XCTAssertEqual(draft.ingestionState, .complete)
        XCTAssertEqual(draft.title, "Completed Exhibition")
        XCTAssertEqual(
            ExhibitionStatisticsQuery.annualCounts(
                records: [draft],
                calendar: calendar
            ),
            [ExhibitionAnnualCount(year: 2026, count: 1)]
        )
        XCTAssertTrue(
            try context.fetch(
                NeedsReviewQueueQuery.descriptor()
            ).isEmpty
        )
    }

    func testDraftUpdateReusesNormalizedVenueWithoutDuplicateOrDoubleCount() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let service = ExhibitionCreationService(context: context)
        let draft = try service.save(
            ExhibitionCreationInput(
                visitDate: date(2026, 7, 25),
                status: .visited,
                venueName: "Musée  D’Art"
            ),
            ingestionState: .needsReview
        )

        try service.update(
            draft,
            with: ExhibitionCreationInput(
                title: "Venue Reuse",
                visitDate: date(2026, 7, 25),
                status: .visited,
                venueName: "  MUSEE D’ART "
            ),
            ingestionState: .complete
        )

        let venues = try context.fetch(FetchDescriptor<VenueRecord>())
        let venue = try XCTUnwrap(venues.first)
        XCTAssertEqual(venues.count, 1)
        XCTAssertEqual(venue.normalizedKey, "musee d’art")
        XCTAssertEqual(venue.usageCount, 1)
        XCTAssertEqual(draft.venue?.persistentModelID, venue.persistentModelID)
    }

    func testCompletingBlankVenueDraftReusesExistingPersonalVenue() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let service = ExhibitionCreationService(context: context)
        _ = try service.save(
            completeInput(
                title: "Existing",
                venueName: "Reuse Gallery"
            ),
            ingestionState: .complete
        )
        let draft = try service.save(
            ExhibitionCreationInput(
                title: "Draft",
                visitDate: date(2026, 7, 25),
                status: .visited
            ),
            ingestionState: .needsReview
        )

        try service.update(
            draft,
            with: completeInput(
                title: "Draft",
                venueName: " reuse gallery "
            ),
            ingestionState: .complete
        )

        let venues = try context.fetch(FetchDescriptor<VenueRecord>())
        XCTAssertEqual(venues.count, 1)
        XCTAssertEqual(venues.first?.usageCount, 2)
        XCTAssertEqual(
            draft.venue?.persistentModelID,
            venues.first?.persistentModelID
        )
    }

    func testDeletingDraftCascadesItsPhotoReferencesAndLeavesOthers() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let service = ExhibitionCreationService(context: context)
        let draft = try service.save(
            ExhibitionCreationInput(
                visitDate: date(2026, 7, 25),
                status: .visited,
                venueName: "Draft Venue",
                photos: [
                    photo("draft-photo", order: 0),
                    photo("draft-photo-2", order: 1),
                ]
            ),
            ingestionState: .needsReview
        )
        _ = try service.save(
            ExhibitionCreationInput(
                title: "Keep",
                visitDate: date(2026, 7, 24),
                status: .visited,
                venueName: "Keep Venue",
                photos: [
                    photo("kept-photo", order: 0),
                ]
            ),
            ingestionState: .complete
        )

        try service.deleteDraft(draft)

        let records = try context.fetch(FetchDescriptor<ExhibitionRecord>())
        let photos = try context.fetch(
            FetchDescriptor<PhotoReferenceRecord>()
        )
        let venues = try context.fetch(FetchDescriptor<VenueRecord>())
        XCTAssertEqual(records.map(\.title), ["Keep"])
        XCTAssertEqual(photos.map(\.localIdentifier), ["kept-photo"])
        XCTAssertEqual(
            venues.first(
                where: { $0.normalizedKey == "draft venue" }
            )?.usageCount,
            0
        )
        XCTAssertTrue(
            try context.fetch(
                NeedsReviewQueueQuery.descriptor()
            ).isEmpty
        )
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(
            from: DateComponents(
                year: year,
                month: month,
                day: day,
                hour: 12
            )
        )!
    }

    private func completeInput(
        title: String,
        venueName: String
    ) -> ExhibitionCreationInput {
        ExhibitionCreationInput(
            title: title,
            visitDate: date(2026, 7, 25),
            status: .visited,
            venueName: venueName
        )
    }

    private func photo(
        _ localIdentifier: String,
        order: Int
    ) -> PhotoReferenceInput {
        PhotoReferenceInput(
            localIdentifier: localIdentifier,
            capturedAt: date(2026, 7, 25),
            sortOrder: order,
            lastAvailability: .available
        )
    }
}
