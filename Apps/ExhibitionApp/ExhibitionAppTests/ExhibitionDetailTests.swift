import SwiftData
import UIKit
import XCTest
@testable import ExhibitionApp

@MainActor
final class ExhibitionDetailTests: XCTestCase {
    func testSetAndClearCoverChangesResolverPriority() async throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let record = try makeRecord(
            title: "Cover Detail",
            photoInputs: [
                photo("album-first", order: 0),
                photo("specified", order: 1),
            ],
            in: context
        )
        let service = ExhibitionDetailService(context: context)
        let photoLibrary = DetailPhotoLibrary(
            availableIdentifiers: ["album-first", "specified"]
        )
        let resolver = CoverSourceResolver(photoLibrary: photoLibrary)
        let specified = try XCTUnwrap(
            record.photos.first {
                $0.localIdentifier == "specified"
            }
        )

        try service.setCover(specified, for: record)
        let specifiedSource = await resolver.resolve(
            record: record,
            in: context
        )
        XCTAssertEqual(
            specifiedSource,
            .photo(localIdentifier: "specified", role: .userSpecified)
        )

        try service.setCover(nil, for: record)
        XCTAssertNil(record.coverPhotoIdentifier)
        let albumSource = await resolver.resolve(
            record: record,
            in: context
        )
        XCTAssertEqual(
            albumSource,
            .photo(localIdentifier: "album-first", role: .albumFirst)
        )
    }

    func testExhibitionAndArtworkNotesPersistAcrossDiskReopen() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(
                path: "ExhibitionDetailTests-\(UUID().uuidString)",
                directoryHint: .isDirectory
            )
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appending(path: "detail.store")

        do {
            let container = try AppModelContainer.make(storeURL: storeURL)
            let record = try makeRecord(
                title: "Persistent Notes",
                photoInputs: [photo("noted-photo", order: 0)],
                in: container.mainContext
            )
            let service = ExhibitionDetailService(
                context: container.mainContext
            )
            try service.updateNotes(
                publicReview: "  Public review  ",
                privateNote: "  Private note  ",
                for: record
            )
            try service.updateArtworkNote(
                "  Artwork caption  ",
                for: try XCTUnwrap(record.photos.first)
            )
        }

        let reopened = try AppModelContainer.make(storeURL: storeURL)
        let record = try XCTUnwrap(
            reopened.mainContext.fetch(
                FetchDescriptor<ExhibitionRecord>()
            ).first
        )
        XCTAssertEqual(record.publicReview, "Public review")
        XCTAssertEqual(record.privateNote, "Private note")
        XCTAssertEqual(record.photos.first?.artworkNote, "Artwork caption")
    }

    func testSuggestionWindowIncludesPreviousVisitAndFollowingCalendarDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let visitDate = date(2026, 7, 10, hour: 15, calendar: calendar)
        let window = try XCTUnwrap(
            PhotoSuggestionWindow(
                visitDate: visitDate,
                calendar: calendar
            )
        )

        XCTAssertEqual(
            window.interval.start,
            date(2026, 7, 9, hour: 0, calendar: calendar)
        )
        XCTAssertEqual(
            window.interval.end,
            date(2026, 7, 12, hour: 0, calendar: calendar)
        )
        XCTAssertTrue(
            window.contains(
                date(2026, 7, 9, hour: 0, calendar: calendar)
            )
        )
        XCTAssertTrue(
            window.contains(
                date(2026, 7, 11, hour: 23, calendar: calendar)
            )
        )
        XCTAssertFalse(
            window.contains(
                date(2026, 7, 8, hour: 23, calendar: calendar)
            )
        )
        XCTAssertFalse(
            window.contains(
                date(2026, 7, 12, hour: 0, calendar: calendar)
            )
        )
        XCTAssertNil(PhotoSuggestionWindow(visitDate: nil, calendar: calendar))
    }

    func testAddingReferencesContinuesSortOrderAndSkipsDuplicates() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let record = try makeRecord(
            title: "Append Photos",
            photoInputs: [
                photo("existing-zero", order: 0),
                photo("existing-three", order: 3),
            ],
            in: context
        )

        let inserted = try ExhibitionDetailService(context: context)
            .addPhotoReferences(
                from: [
                    PhotoAssetMetadata(
                        localIdentifier: "existing-zero",
                        creationDate: nil
                    ),
                    PhotoAssetMetadata(
                        localIdentifier: "new-a",
                        creationDate: Date(timeIntervalSince1970: 100)
                    ),
                    PhotoAssetMetadata(
                        localIdentifier: "new-b",
                        creationDate: Date(timeIntervalSince1970: 200)
                    ),
                    PhotoAssetMetadata(
                        localIdentifier: "new-a",
                        creationDate: nil
                    ),
                ],
                to: record
            )

        XCTAssertEqual(
            inserted.map(\.localIdentifier),
            ["new-a", "new-b"]
        )
        XCTAssertEqual(inserted.map(\.sortOrder), [4, 5])
        XCTAssertEqual(
            record.photos.sorted { $0.sortOrder < $1.sortOrder }
                .map(\.sortOrder),
            [0, 3, 4, 5]
        )
    }

    func testRemovingReferenceLeavesOtherRecordsAndSystemServiceUntouched() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let first = try makeRecord(
            title: "First",
            photoInputs: [
                photo("remove-me", order: 0),
                photo("keep-with-first", order: 1),
            ],
            in: context
        )
        let second = try makeRecord(
            title: "Second",
            photoInputs: [photo("keep-with-second", order: 0)],
            in: context
        )
        let toRemove = try XCTUnwrap(
            first.photos.first {
                $0.localIdentifier == "remove-me"
            }
        )
        try ExhibitionDetailService(context: context)
            .setCover(toRemove, for: first)

        try ExhibitionDetailService(context: context)
            .removePhotoReference(toRemove, from: first)

        XCTAssertNil(first.coverPhotoIdentifier)
        XCTAssertEqual(
            first.photos.map(\.localIdentifier),
            ["keep-with-first"]
        )
        XCTAssertEqual(
            second.photos.map(\.localIdentifier),
            ["keep-with-second"]
        )
        XCTAssertEqual(
            try context.fetchCount(
                FetchDescriptor<PhotoReferenceRecord>()
            ),
            2
        )
    }

    private func makeRecord(
        title: String,
        photoInputs: [PhotoReferenceInput],
        in context: ModelContext
    ) throws -> ExhibitionRecord {
        try ExhibitionCreationService(context: context).save(
            ExhibitionCreationInput(
                title: title,
                visitDate: Date(timeIntervalSince1970: 1_784_000_000),
                status: .visited,
                venueName: "Detail Museum",
                photos: photoInputs
            ),
            ingestionState: .complete
        )
    }

    private func photo(
        _ identifier: String,
        order: Int
    ) -> PhotoReferenceInput {
        PhotoReferenceInput(
            localIdentifier: identifier,
            capturedAt: nil,
            sortOrder: order,
            lastAvailability: .available
        )
    }

    private func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        hour: Int,
        calendar: Calendar
    ) -> Date {
        calendar.date(
            from: DateComponents(
                year: year,
                month: month,
                day: day,
                hour: hour
            )
        )!
    }
}

@MainActor
private final class DetailPhotoLibrary: PhotoLibraryServing {
    let availableIdentifiers: Set<String>

    init(availableIdentifiers: Set<String>) {
        self.availableIdentifiers = availableIdentifiers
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
        localIdentifiers
            .filter(availableIdentifiers.contains)
            .map {
                PhotoAssetMetadata(
                    localIdentifier: $0,
                    creationDate: nil
                )
            }
    }

    func thumbnail(
        for localIdentifier: String,
        targetSize: CGSize
    ) async -> UIImage? {
        nil
    }

    func originalImageData(
        for localIdentifier: String
    ) async throws -> Data {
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
