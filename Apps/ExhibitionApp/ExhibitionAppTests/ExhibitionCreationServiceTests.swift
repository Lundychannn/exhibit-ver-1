import ExhibitionPosterAppIntegration
import SwiftData
import XCTest
@testable import ExhibitionApp

@MainActor
final class ExhibitionCreationServiceTests: XCTestCase {
    func testVenueAndTagNormalizedKeysDeduplicate() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let service = ExhibitionCreationService(context: context)

        var first = validInput(title: "First")
        first.venueName = "Musée  D’Art"
        first.tagNames = ["Immersive"]
        try service.save(first, ingestionState: .complete)

        var second = validInput(title: "Second")
        second.venueName = "  MUSEE D’ART  "
        second.tagNames = [" immersive "]
        try service.save(second, ingestionState: .complete)

        let venues = try context.fetch(FetchDescriptor<VenueRecord>())
        let tags = try context.fetch(FetchDescriptor<TagRecord>())
        let venue = try XCTUnwrap(venues.first)

        XCTAssertEqual(venues.count, 1)
        XCTAssertEqual(venue.canonicalName, "Musée D’Art")
        XCTAssertEqual(venue.normalizedKey, "musee d’art")
        XCTAssertEqual(venue.usageCount, 2)
        XCTAssertEqual(venue.aliases, ["MUSEE D’ART"])
        XCTAssertEqual(tags.count, 1)
        XCTAssertEqual(tags.first?.exhibitions.count, 2)
    }

    func testNeedsReviewDraftCanBeIncompleteAndQueried() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let service = ExhibitionCreationService(
            context: context,
            seedGenerator: { 41 }
        )

        let draft = try service.save(
            ExhibitionCreationInput(),
            ingestionState: .needsReview
        )
        let needsReviewRawValue = IngestionState.needsReview.rawValue
        let descriptor = FetchDescriptor<ExhibitionRecord>(
            predicate: #Predicate { $0.ingestionStateRawValue == needsReviewRawValue }
        )
        let queue = try context.fetch(descriptor)
        let cover = try XCTUnwrap(draft.generatedCover)

        XCTAssertEqual(queue.map(\.id), [draft.id])
        XCTAssertEqual(cover.title, "未命名展覽")
        XCTAssertEqual(cover.seed, 41)
    }

    func testEachCreationPersistsANewGeneratedCoverSeed() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        var seeds = [101, 202]
        let service = ExhibitionCreationService(
            context: context,
            seedGenerator: { seeds.removeFirst() }
        )

        let first = try service.save(validInput(title: "First Seed"), ingestionState: .complete)
        let second = try service.save(validInput(title: "Second Seed"), ingestionState: .complete)
        let firstSeed = try XCTUnwrap(first.generatedCover?.seed)
        let secondSeed = try XCTUnwrap(second.generatedCover?.seed)

        XCTAssertEqual(firstSeed, 101)
        XCTAssertEqual(secondSeed, 202)
        XCTAssertNotEqual(firstSeed, secondSeed)
    }

    func testCompletedVisitedRecordRequiresVisitDate() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let service = ExhibitionCreationService(context: container.mainContext)
        var input = validInput(title: "Missing Date")
        input.visitDate = nil

        XCTAssertThrowsError(try service.save(input, ingestionState: .complete)) { error in
            XCTAssertEqual(error as? ExhibitionCreationError, .visitDateRequired)
        }
    }

    private func validInput(title: String) -> ExhibitionCreationInput {
        ExhibitionCreationInput(
            title: title,
            visitDate: .now,
            status: .visited,
            venueName: "Default Venue"
        )
    }
}
