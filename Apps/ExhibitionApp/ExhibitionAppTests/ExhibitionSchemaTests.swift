import ExhibitionPosterAppIntegration
import Foundation
import SwiftData
import XCTest
@testable import ExhibitionApp

@MainActor
final class ExhibitionSchemaTests: XCTestCase {
    func testEveryModelRoundTripsInMemoryWithRelationshipsIntact() throws {
        let container = try AppModelContainer.make(inMemory: true)
        try seedCompleteGraph(in: container)
        try assertCompleteGraph(in: container)
    }

    func testEveryModelRoundTripsThroughDiskReopen() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "ExhibitionAppTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appending(path: "v1.store")

        do {
            let container = try AppModelContainer.make(storeURL: storeURL)
            try seedCompleteGraph(in: container)
        }

        let reopenedContainer = try AppModelContainer.make(storeURL: storeURL)
        try assertCompleteGraph(in: reopenedContainer)
    }

    func testMigrationPlanIsInstalledForV1() throws {
        let container = try AppModelContainer.make(inMemory: true)

        XCTAssertEqual(ExhibitionSchemaV1.versionIdentifier, Schema.Version(1, 0, 0))
        XCTAssertEqual(ExhibitionMigrationPlan.schemas.count, 1)
        XCTAssertTrue(ExhibitionMigrationPlan.stages.isEmpty)
        XCTAssertNotNil(container.migrationPlan)
    }

    func testFilterBackedEnumRawKeysAreQueryable() throws {
        let container = try AppModelContainer.make(inMemory: true)
        try seedCompleteGraph(in: container)
        let context = container.mainContext
        let visitedRawValue = ExhibitionStatus.visited.rawValue
        let availableRawValue = PhotoAvailabilityStatus.available.rawValue

        let visited = try context.fetch(
            FetchDescriptor<ExhibitionRecord>(
                predicate: #Predicate { $0.statusRawValue == visitedRawValue }
            )
        )
        let availablePhotos = try context.fetch(
            FetchDescriptor<PhotoReferenceRecord>(
                predicate: #Predicate { $0.lastAvailabilityRawValue == availableRawValue }
            )
        )

        XCTAssertEqual(visited.count, 1)
        XCTAssertEqual(availablePhotos.count, 1)
    }

    private func seedCompleteGraph(in container: ModelContainer) throws {
        let context = container.mainContext
        let timestamp = Date(timeIntervalSince1970: 1_725_000_000)
        let service = ExhibitionCreationService(context: context, now: { timestamp })
        let input = ExhibitionCreationInput(
            title: "Light as Space",
            startDate: timestamp.addingTimeInterval(-86_400),
            endDate: timestamp.addingTimeInterval(86_400),
            visitDate: timestamp,
            status: .visited,
            rating: 5,
            publicReview: "A precise public note.",
            privateNote: "A private note.",
            coverPhotoIdentifier: "cover-asset",
            venueName: "Power Station of Art",
            venueAddress: "200 Huayuangang Road",
            venueCity: "Shanghai",
            tagNames: ["Light"]
        )
        let exhibition = try service.save(input, ingestionState: .complete)
        let photo = PhotoReferenceRecord(
            localIdentifier: "photo-asset-1",
            capturedAt: timestamp,
            sortOrder: 1,
            artworkNote: "Blue room",
            lastAvailability: .available,
            exhibition: exhibition
        )
        exhibition.photos.append(photo)
        context.insert(photo)
        context.insert(YearWallState(year: 2024, roomOrdinal: 0, wallSeed: 7))
        try context.save()
    }

    private func assertCompleteGraph(in container: ModelContainer) throws {
        let context = container.mainContext
        let exhibitions = try context.fetch(FetchDescriptor<ExhibitionRecord>())
        let venues = try context.fetch(FetchDescriptor<VenueRecord>())
        let photos = try context.fetch(FetchDescriptor<PhotoReferenceRecord>())
        let tags = try context.fetch(FetchDescriptor<TagRecord>())
        let wallStates = try context.fetch(FetchDescriptor<YearWallState>())
        let covers = try context.fetch(FetchDescriptor<ExhibitionCoverRecord>())

        XCTAssertEqual(exhibitions.count, 1)
        XCTAssertEqual(venues.count, 1)
        XCTAssertEqual(photos.count, 1)
        XCTAssertEqual(tags.count, 1)
        XCTAssertEqual(wallStates.count, 1)
        XCTAssertEqual(covers.count, 1)

        let exhibition = try XCTUnwrap(exhibitions.first)
        XCTAssertEqual(exhibition.venue?.canonicalName, "Power Station of Art")
        XCTAssertEqual(exhibition.photos.first?.localIdentifier, "photo-asset-1")
        XCTAssertEqual(exhibition.tags.first?.displayName, "Light")
        XCTAssertEqual(exhibition.generatedCover?.title, "Light as Space")
        XCTAssertEqual(venues.first?.exhibitions.first?.id, exhibition.id)
        XCTAssertEqual(photos.first?.exhibition?.id, exhibition.id)
        XCTAssertEqual(tags.first?.exhibitions.first?.id, exhibition.id)
        XCTAssertEqual(wallStates.first?.wallSeed, 7)
    }
}
