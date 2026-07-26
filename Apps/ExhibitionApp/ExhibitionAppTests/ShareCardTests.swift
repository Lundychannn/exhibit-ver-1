import SwiftData
import UIKit
import XCTest
@testable import ExhibitionApp

@MainActor
final class ShareCardTests: XCTestCase {
    func testImageRendererProducesExactStoryPixelDimensions() throws {
        let content = ExhibitionShareCardContent(
            title: "Exact Pixels",
            venueName: "Renderer Museum",
            visitDate: date(2026, 7, 26),
            cover: .generated(
                GeneratedCoverDescriptor(
                    title: "Exact Pixels",
                    seed: 1_212,
                    paletteVersion: .current
                )
            )
        )

        let image = try ExhibitionShareCardImageRenderer().render(content)
        let cgImage = try XCTUnwrap(image.cgImage)

        XCTAssertEqual(cgImage.width, 1_080)
        XCTAssertEqual(cgImage.height, 1_920)
        XCTAssertEqual(image.size, CGSize(width: 540, height: 960))
        XCTAssertEqual(image.scale, 2)
    }

    func testPhotoDataCompletesBeforeSynchronousSnapshotBegins() async throws {
        let container = try AppModelContainer.make(inMemory: true)
        let record = try makeRecord(
            photoIdentifier: "preloaded-photo",
            in: container.mainContext
        )
        let events = ShareCardEventLog()
        let photoLibrary = ShareCardPhotoLibrary(
            availableIdentifiers: ["preloaded-photo"],
            originalImageData: makePhotoData(),
            events: events
        )
        let snapshotRenderer = RecordingShareCardSnapshotRenderer(
            events: events
        )

        let output = try await ExhibitionShareCardRenderingService(
            photoLibrary: photoLibrary,
            snapshotRenderer: snapshotRenderer
        ).render(
            record: record,
            in: container.mainContext
        )

        XCTAssertEqual(
            events.values,
            [
                "availability:preloaded-photo",
                "original-start:preloaded-photo",
                "original-complete:preloaded-photo",
                "snapshot",
            ]
        )
        XCTAssertEqual(snapshotRenderer.capturedCover, .photo)
        XCTAssertEqual(
            output.coverOutcome,
            .photo(
                localIdentifier: "preloaded-photo",
                role: .userSpecified
            )
        )
        XCTAssertEqual(output.pixelWidth, 1_080)
        XCTAssertEqual(output.pixelHeight, 1_920)
    }

    func testRecordWithoutPhotosRendersGeneratedCoverWithoutPhotoLoad() async throws {
        let container = try AppModelContainer.make(inMemory: true)
        let record = try makeRecord(
            photoIdentifier: nil,
            in: container.mainContext
        )
        let events = ShareCardEventLog()
        let photoLibrary = ShareCardPhotoLibrary(
            availableIdentifiers: [],
            originalImageData: nil,
            events: events
        )
        let snapshotRenderer = RecordingShareCardSnapshotRenderer(
            events: events
        )

        let output = try await ExhibitionShareCardRenderingService(
            photoLibrary: photoLibrary,
            snapshotRenderer: snapshotRenderer
        ).render(
            record: record,
            in: container.mainContext
        )

        XCTAssertEqual(events.values, ["snapshot"])
        XCTAssertEqual(snapshotRenderer.capturedCover, .generated)
        XCTAssertEqual(output.coverOutcome, .generated)
        XCTAssertEqual(photoLibrary.originalImageRequestCount, 0)
    }

    func testFailedPhotoPreloadMarksReferenceUnavailableAndRendersGeneratedFallback() async throws {
        let container = try AppModelContainer.make(inMemory: true)
        let record = try makeRecord(
            photoIdentifier: "missing-original",
            in: container.mainContext
        )
        let events = ShareCardEventLog()
        let photoLibrary = ShareCardPhotoLibrary(
            availableIdentifiers: ["missing-original"],
            originalImageData: nil,
            events: events
        )
        let snapshotRenderer = RecordingShareCardSnapshotRenderer(
            events: events
        )

        let output = try await ExhibitionShareCardRenderingService(
            photoLibrary: photoLibrary,
            snapshotRenderer: snapshotRenderer
        ).render(
            record: record,
            in: container.mainContext
        )

        XCTAssertEqual(
            events.values,
            [
                "availability:missing-original",
                "original-start:missing-original",
                "original-failed:missing-original",
                "snapshot",
            ]
        )
        XCTAssertEqual(snapshotRenderer.capturedCover, .generated)
        XCTAssertEqual(output.coverOutcome, .generated)
        XCTAssertEqual(record.photos.first?.lastAvailability, .unavailable)
        XCTAssertEqual(
            try container.mainContext.fetchCount(
                FetchDescriptor<PhotoReferenceRecord>()
            ),
            1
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

    private func makeRecord(
        photoIdentifier: String?,
        in context: ModelContext
    ) throws -> ExhibitionRecord {
        var input = ExhibitionCreationInput(
            title: "Share Card Exhibition",
            visitDate: date(2026, 7, 26),
            status: .visited,
            generatedCoverSeed: 12_012,
            venueName: "Share Museum"
        )
        if let photoIdentifier {
            input.coverPhotoIdentifier = photoIdentifier
            input.photos = [
                PhotoReferenceInput(
                    localIdentifier: photoIdentifier,
                    capturedAt: date(2026, 7, 26),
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

    private func makePhotoData() -> Data {
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: 120, height: 160)
        )
        let image = renderer.image { context in
            UIColor.systemTeal.setFill()
            context.fill(
                CGRect(x: 0, y: 0, width: 120, height: 160)
            )
        }
        return image.pngData()!
    }
}

@MainActor
private final class ShareCardEventLog {
    var values: [String] = []
}

private enum CapturedShareCardCover: Equatable {
    case photo
    case generated
}

@MainActor
private final class RecordingShareCardSnapshotRenderer:
    ExhibitionShareCardSnapshotRendering
{
    private let events: ShareCardEventLog
    private(set) var capturedCover: CapturedShareCardCover?

    init(events: ShareCardEventLog) {
        self.events = events
    }

    func render(
        _ content: ExhibitionShareCardContent
    ) throws -> UIImage {
        events.values.append("snapshot")
        switch content.cover {
        case .photo:
            capturedCover = .photo
        case .generated:
            capturedCover = .generated
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(
            size: CGSize(width: 1_080, height: 1_920),
            format: format
        ).image { context in
            UIColor.white.setFill()
            context.fill(
                CGRect(x: 0, y: 0, width: 1_080, height: 1_920)
            )
        }
    }
}

@MainActor
private final class ShareCardPhotoLibrary: PhotoLibraryServing {
    let availableIdentifiers: Set<String>
    let suppliedOriginalImageData: Data?
    let events: ShareCardEventLog
    private(set) var originalImageRequestCount = 0

    init(
        availableIdentifiers: Set<String>,
        originalImageData: Data?,
        events: ShareCardEventLog
    ) {
        self.availableIdentifiers = availableIdentifiers
        suppliedOriginalImageData = originalImageData
        self.events = events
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
        []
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
        originalImageRequestCount += 1
        events.values.append("original-start:\(localIdentifier)")
        guard let suppliedOriginalImageData else {
            events.values.append("original-failed:\(localIdentifier)")
            throw PhotoLibraryServiceError.imageDataUnavailable(
                localIdentifier
            )
        }
        events.values.append("original-complete:\(localIdentifier)")
        return suppliedOriginalImageData
    }

    func isAssetAvailable(
        _ localIdentifier: String
    ) async -> Bool {
        events.values.append("availability:\(localIdentifier)")
        return availableIdentifiers.contains(localIdentifier)
    }

    func presentLimitedLibraryPicker() async throws {}

    func saveCapturedImage(
        _ image: UIImage
    ) async throws -> PhotoAssetMetadata {
        throw PhotoLibraryServiceError.assetCreationFailed
    }
}
