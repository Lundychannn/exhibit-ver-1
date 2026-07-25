import SwiftData
import UIKit
import XCTest
@testable import ExhibitionApp

@MainActor
final class PhotoLibraryServiceTests: XCTestCase {
    func testModalDayUsesMostFrequentCalendarDayAndFirstOccurrenceForTies() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let dayOneMorning = date(2026, 7, 3, hour: 9, calendar: calendar)
        let dayOneEvening = date(2026, 7, 3, hour: 20, calendar: calendar)
        let dayTwo = date(2026, 7, 4, hour: 12, calendar: calendar)

        XCTAssertEqual(
            PhotoVisitDateResolver.modalDay(
                from: [dayOneMorning, nil, dayTwo, dayOneEvening],
                calendar: calendar
            ),
            calendar.startOfDay(for: dayOneMorning)
        )
        XCTAssertEqual(
            PhotoVisitDateResolver.modalDay(from: [dayTwo, dayOneMorning], calendar: calendar),
            calendar.startOfDay(for: dayTwo)
        )
        XCTAssertNil(PhotoVisitDateResolver.modalDay(from: [nil, nil], calendar: calendar))
    }

    func testCreationPersistsPhotoReferencesWithCaptureDatesAndOrdering() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let earlier = Date(timeIntervalSince1970: 100)
        let later = Date(timeIntervalSince1970: 200)
        let input = ExhibitionCreationInput(
            title: "Photo-backed Exhibition",
            visitDate: later,
            status: .visited,
            venueName: "Photo Museum",
            photos: [
                PhotoReferenceInput(
                    localIdentifier: "second-selected",
                    capturedAt: later,
                    sortOrder: 1,
                    lastAvailability: .available
                ),
                PhotoReferenceInput(
                    localIdentifier: "first-selected",
                    capturedAt: earlier,
                    sortOrder: 0,
                    lastAvailability: .available
                ),
            ]
        )

        let record = try ExhibitionCreationService(context: context)
            .save(input, ingestionState: .complete)
        let photos = record.photos.sorted { $0.sortOrder < $1.sortOrder }

        XCTAssertEqual(photos.map(\.localIdentifier), ["first-selected", "second-selected"])
        XCTAssertEqual(photos.map(\.capturedAt), [earlier, later])
        XCTAssertEqual(photos.map(\.lastAvailability), [.available, .available])
        XCTAssertTrue(photos.allSatisfy { $0.exhibition?.id == record.id })
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<PhotoReferenceRecord>()), 2)
    }

    func testSelectionCoordinatorHandlesFullLimitedAndDeniedAuthorization() async throws {
        let full = MockPhotoLibraryService(
            authorization: .full,
            metadata: [PhotoAssetMetadata(localIdentifier: "one", creationDate: nil)]
        )
        let fullResolution = await PhotoSelectionCoordinator(photoLibrary: full)
            .resolve(localIdentifiers: ["one"])
        XCTAssertEqual(
            fullResolution,
            .ready([PhotoAssetMetadata(localIdentifier: "one", creationDate: nil)])
        )

        let limited = MockPhotoLibraryService(
            authorization: .limited,
            metadata: [PhotoAssetMetadata(localIdentifier: "one", creationDate: nil)]
        )
        limited.onPresentLimitedLibraryPicker = {
            limited.assetMetadata.append(
                PhotoAssetMetadata(localIdentifier: "two", creationDate: nil)
            )
        }
        let limitedBeforeExpansion = await PhotoSelectionCoordinator(photoLibrary: limited)
            .resolve(localIdentifiers: ["one", "two"])
        XCTAssertEqual(
            limitedBeforeExpansion,
            .needsLimitedLibraryExpansion(missingIdentifiers: ["two"])
        )
        try await limited.presentLimitedLibraryPicker()
        let limitedAfterExpansion = await PhotoSelectionCoordinator(photoLibrary: limited)
            .resolve(localIdentifiers: ["one", "two"])
        XCTAssertEqual(
            limitedAfterExpansion,
            .ready([
                PhotoAssetMetadata(localIdentifier: "one", creationDate: nil),
                PhotoAssetMetadata(localIdentifier: "two", creationDate: nil),
            ])
        )
        XCTAssertEqual(limited.limitedPickerPresentationCount, 1)

        let denied = MockPhotoLibraryService(authorization: .denied)
        let deniedResolution = await PhotoSelectionCoordinator(photoLibrary: denied)
            .resolve(localIdentifiers: ["one"])
        XCTAssertEqual(
            deniedResolution,
            .denied
        )
    }

    func testUnavailableRefreshUpdatesStatusButRetainsReference() async throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let reference = PhotoReferenceRecord(
            localIdentifier: "missing",
            lastAvailability: .available
        )
        context.insert(reference)
        try context.save()
        let photoLibrary = MockPhotoLibraryService(
            authorization: .full,
            availableIdentifiers: []
        )

        let available = try await PhotoReferenceAvailabilityUpdater.refresh(
            reference,
            using: photoLibrary,
            in: context
        )

        XCTAssertFalse(available)
        XCTAssertEqual(reference.lastAvailability, .unavailable)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<PhotoReferenceRecord>()), 1)
    }

    func testDeniedPhotoAuthorizationDoesNotBlockPureManualCreation() async throws {
        let denied = MockPhotoLibraryService(authorization: .denied)
        let deniedResolution = await PhotoSelectionCoordinator(photoLibrary: denied)
            .resolve(localIdentifiers: ["asset"])
        XCTAssertEqual(
            deniedResolution,
            .denied
        )

        let container = try AppModelContainer.make(inMemory: true)
        let record = try ExhibitionCreationService(context: container.mainContext).save(
            ExhibitionCreationInput(
                title: "Manual Only",
                visitDate: .now,
                status: .visited,
                venueName: "Offline Venue"
            ),
            ingestionState: .complete
        )
        XCTAssertEqual(record.title, "Manual Only")
        XCTAssertTrue(record.photos.isEmpty)
    }

    private func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        hour: Int,
        calendar: Calendar
    ) -> Date {
        calendar.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour)
        )!
    }
}

@MainActor
private final class MockPhotoLibraryService: PhotoLibraryServing {
    var authorization: PhotoLibraryAuthorizationStatus
    var assetMetadata: [PhotoAssetMetadata]
    var availableIdentifiers: Set<String>
    var limitedPickerPresentationCount = 0
    var onPresentLimitedLibraryPicker: (() -> Void)?

    init(
        authorization: PhotoLibraryAuthorizationStatus,
        metadata: [PhotoAssetMetadata] = [],
        availableIdentifiers: Set<String>? = nil
    ) {
        self.authorization = authorization
        assetMetadata = metadata
        self.availableIdentifiers = availableIdentifiers ?? Set(metadata.map(\.localIdentifier))
    }

    func authorizationStatus(for accessLevel: PhotoLibraryAccessLevel) -> PhotoLibraryAuthorizationStatus {
        authorization
    }

    func requestAuthorization(for accessLevel: PhotoLibraryAccessLevel) async -> PhotoLibraryAuthorizationStatus {
        authorization
    }

    func metadata(for localIdentifiers: [String]) async -> [PhotoAssetMetadata] {
        let byIdentifier = Dictionary(uniqueKeysWithValues: assetMetadata.map { ($0.localIdentifier, $0) })
        return localIdentifiers.compactMap { byIdentifier[$0] }
    }

    func thumbnail(for localIdentifier: String, targetSize: CGSize) async -> UIImage? {
        nil
    }

    func originalImageData(for localIdentifier: String) async throws -> Data {
        Data()
    }

    func isAssetAvailable(_ localIdentifier: String) async -> Bool {
        availableIdentifiers.contains(localIdentifier)
    }

    func presentLimitedLibraryPicker() async throws {
        limitedPickerPresentationCount += 1
        onPresentLimitedLibraryPicker?()
        availableIdentifiers = Set(assetMetadata.map(\.localIdentifier))
    }

    func saveCapturedImage(_ image: UIImage) async throws -> PhotoAssetMetadata {
        PhotoAssetMetadata(localIdentifier: "captured", creationDate: .now)
    }
}
