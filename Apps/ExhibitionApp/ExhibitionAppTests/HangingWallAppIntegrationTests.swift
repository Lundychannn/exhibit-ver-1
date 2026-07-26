import ExhibitionPosterLayout
import SwiftData
import UIKit
import XCTest
@testable import ExhibitionApp

@MainActor
final class HangingWallAppIntegrationTests: XCTestCase {
    func testRecordsMapToOrderedItemsWithPhotoRatiosAndOneFeaturedRecord() async throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let photoLibrary = WallPhotoLibrary(
            availableIdentifiers: ["photo-a", "photo-b"],
            metadataByIdentifier: [
                "photo-a": PhotoAssetMetadata(
                    localIdentifier: "photo-a",
                    creationDate: nil,
                    pixelWidth: 700,
                    pixelHeight: 1_000
                ),
                "photo-b": PhotoAssetMetadata(
                    localIdentifier: "photo-b",
                    creationDate: nil,
                    pixelWidth: 500,
                    pixelHeight: 1_000
                ),
            ]
        )

        let january = try create(
            title: "January Photo",
            visitDate: date(2025, 1, 10),
            rating: 4,
            photoIdentifier: "photo-a",
            in: context
        )
        let february = try create(
            title: "February Generated",
            visitDate: date(2025, 2, 10),
            rating: 5,
            in: context
        )
        let march = try create(
            title: "March Photo",
            visitDate: date(2025, 3, 10),
            rating: 5,
            photoIdentifier: "photo-b",
            in: context
        )
        let ordered = ExhibitionHistoryQuery.orderedRecords(
            forYear: 2025,
            from: [march, january, february],
            calendar: calendar
        )

        let entries = await HangingWallRecordAdapter(
            photoLibrary: photoLibrary
        ).entries(
            from: ordered,
            in: context
        )

        XCTAssertEqual(entries.map(\.recordID), [
            january.id,
            february.id,
            march.id,
        ])
        let aspectRatios = entries.map(\.item.displayAspectRatio)
        XCTAssertEqual(aspectRatios[0], 0.70, accuracy: 0.000_001)
        XCTAssertEqual(aspectRatios[1], 0.75, accuracy: 0.000_001)
        XCTAssertEqual(aspectRatios[2], 0.66, accuracy: 0.000_001)
        XCTAssertEqual(entries.map(\.item.isFeatured), [false, true, false])

        guard case .photo(localIdentifier: "photo-a", role: .userSpecified)
            = entries[0].source else {
            return XCTFail("January should use its specified photo")
        }
        guard case .generated = entries[1].source else {
            return XCTFail("February should use its generated cover")
        }
    }

    func testYearWallStateIsCreatedOnceAndPersistsAcrossDiskReopen() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(
                path: "YearWallStateTests-\(UUID().uuidString)",
                directoryHint: .isDirectory
            )
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appending(path: "wall-state.store")

        do {
            let container = try AppModelContainer.make(storeURL: storeURL)
            let store = YearWallStateStore(
                context: container.mainContext,
                seedGenerator: { 81_414 }
            )
            let first = try store.state(for: 2025, roomOrdinal: 0)
            let second = try store.state(for: 2025, roomOrdinal: 0)

            XCTAssertTrue(first === second)
            XCTAssertEqual(first.wallSeed, 81_414)
            XCTAssertEqual(
                try container.mainContext.fetchCount(
                    FetchDescriptor<YearWallState>()
                ),
                1
            )
        }

        let reopened = try AppModelContainer.make(storeURL: storeURL)
        let persisted = try YearWallStateStore(
            context: reopened.mainContext,
            seedGenerator: { 999 }
        ).state(for: 2025, roomOrdinal: 0)

        XCTAssertEqual(persisted.wallSeed, 81_414)
        XCTAssertEqual(persisted.roomOrdinal, 0)
    }

    func testRerollChangesWallSeedAndPersistsWithoutTouchingCoverSeed() throws {
        let container = try AppModelContainer.make(inMemory: true)
        var generatedSeeds = [700, 700]
        let store = YearWallStateStore(
            context: container.mainContext,
            seedGenerator: { generatedSeeds.removeFirst() }
        )
        let state = try store.state(for: 2026)
        let record = try create(
            title: "Independent Seeds",
            visitDate: date(2026, 4, 2),
            rating: 4,
            generatedCoverSeed: 91,
            in: container.mainContext
        )

        let rerolledSeed = try store.reroll(state)
        let fetched = try container.mainContext.fetch(
            FetchDescriptor<YearWallState>()
        )

        XCTAssertEqual(rerolledSeed, 701)
        XCTAssertEqual(fetched.first?.wallSeed, 701)
        XCTAssertEqual(record.generatedCover?.seed, 91)
    }

    func testSameItemsSeedAndWidthProduceTheSamePlan() {
        let items = [
            HangingWallItem(id: UUID(1), displayAspectRatio: 0.70),
            HangingWallItem.generated(id: UUID(2), isFeatured: true),
            HangingWallItem(id: UUID(3), displayAspectRatio: 0.66),
        ]
        let engine = HangingWallEngine()

        let first = engine.layout(
            items: items,
            wallSeed: 83_030,
            containerWidth: 348
        )
        let second = engine.layout(
            items: items,
            wallSeed: 83_030,
            containerWidth: 348
        )

        XCTAssertEqual(planDigest(first), planDigest(second))
    }

    func testYearIntroductionUsesCountAndMostFrequentVenue() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let records = [
            try create(
                title: "One",
                visitDate: date(2025, 1, 1),
                rating: nil,
                venueName: "Alpha Museum",
                in: context
            ),
            try create(
                title: "Two",
                visitDate: date(2025, 2, 1),
                rating: nil,
                venueName: "Alpha Museum",
                in: context
            ),
            try create(
                title: "Three",
                visitDate: date(2025, 3, 1),
                rating: nil,
                venueName: "Beta Gallery",
                in: context
            ),
        ]

        XCTAssertEqual(
            YearWallIntroduction.text(year: 2025, records: records),
            "2025 年共記錄 3 個展覽，最常去 Alpha Museum（2 次）。"
        )
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(
            from: DateComponents(year: year, month: month, day: day)
        )!
    }

    private func create(
        title: String,
        visitDate: Date,
        rating: Int?,
        venueName: String = "Wall Museum",
        photoIdentifier: String? = nil,
        generatedCoverSeed: Int = 42,
        in context: ModelContext
    ) throws -> ExhibitionRecord {
        var input = ExhibitionCreationInput()
        input.title = title
        input.visitDate = visitDate
        input.status = .visited
        input.rating = rating
        input.venueName = venueName
        input.coverPhotoIdentifier = photoIdentifier
        input.generatedCoverSeed = generatedCoverSeed
        if let photoIdentifier {
            input.photos = [
                PhotoReferenceInput(
                    localIdentifier: photoIdentifier,
                    capturedAt: visitDate,
                    sortOrder: 0,
                    lastAvailability: .unknown
                ),
            ]
        }
        return try ExhibitionCreationService(context: context).save(
            input,
            ingestionState: .complete
        )
    }

    private func planDigest(
        _ plan: HangingWallPlan<UUID>
    ) -> [String] {
        plan.placements.map { placement in
            [
                placement.item.id.uuidString,
                String(placement.sourceIndex),
                String(placement.x),
                String(placement.y),
                String(placement.width),
                String(placement.height),
                String(placement.rowIndex),
                placement.template.rawValue,
                String(placement.slotIndex),
            ].joined(separator: "|")
        }
    }
}

@MainActor
private final class WallPhotoLibrary: PhotoLibraryServing {
    let availableIdentifiers: Set<String>
    let metadataByIdentifier: [String: PhotoAssetMetadata]

    init(
        availableIdentifiers: Set<String>,
        metadataByIdentifier: [String: PhotoAssetMetadata]
    ) {
        self.availableIdentifiers = availableIdentifiers
        self.metadataByIdentifier = metadataByIdentifier
    }

    func authorizationStatus(
        for accessLevel: PhotoLibraryAccessLevel
    ) -> PhotoLibraryAuthorizationStatus {
        .full
    }

    func requestAuthorization(
        for accessLevel: PhotoLibraryAccessLevel
    ) async -> PhotoLibraryAuthorizationStatus {
        .full
    }

    func metadata(
        for localIdentifiers: [String]
    ) async -> [PhotoAssetMetadata] {
        localIdentifiers.compactMap { metadataByIdentifier[$0] }
    }

    func thumbnail(
        for localIdentifier: String,
        targetSize: CGSize
    ) async -> UIImage? {
        nil
    }

    func originalImageData(for localIdentifier: String) async throws -> Data {
        Data()
    }

    func isAssetAvailable(_ localIdentifier: String) async -> Bool {
        availableIdentifiers.contains(localIdentifier)
    }

    func presentLimitedLibraryPicker() async throws {}

    func saveCapturedImage(_ image: UIImage) async throws -> PhotoAssetMetadata {
        throw PhotoLibraryServiceError.assetCreationFailed
    }
}

private extension UUID {
    init(_ finalByte: UInt8) {
        self.init(
            uuid: (
                0, 0, 0, 0,
                0, 0, 0, 0,
                0, 0, 0, 0,
                0, 0, 0, finalByte
            )
        )
    }
}
