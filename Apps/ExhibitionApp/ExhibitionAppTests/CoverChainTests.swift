import SwiftData
import UIKit
import XCTest
@testable import ExhibitionApp

@MainActor
final class CoverChainTests: XCTestCase {
    func testResolverUsesThreeTiersAndPersistsUnavailableFallbacks() async throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let photoLibrary = CoverChainPhotoLibrary(
            availableIdentifiers: ["specified", "album-first"]
        )
        let record = try ExhibitionCreationService(context: context).save(
            ExhibitionCreationInput(
                title: "Three Tier Cover",
                visitDate: .now,
                status: .visited,
                coverPhotoIdentifier: "specified",
                generatedCoverSeed: 42,
                venueName: "Resolver Museum",
                photos: [
                    PhotoReferenceInput(
                        localIdentifier: "specified",
                        capturedAt: nil,
                        sortOrder: 1,
                        lastAvailability: .unknown
                    ),
                    PhotoReferenceInput(
                        localIdentifier: "album-first",
                        capturedAt: nil,
                        sortOrder: 0,
                        lastAvailability: .unknown
                    ),
                ]
            ),
            ingestionState: .complete
        )
        let resolver = CoverSourceResolver(photoLibrary: photoLibrary)

        let specifiedResolution = await resolver.resolve(record: record, in: context)
        XCTAssertEqual(
            specifiedResolution,
            .photo(localIdentifier: "specified", role: .userSpecified)
        )

        photoLibrary.availableIdentifiers = ["album-first"]
        let albumResolution = await resolver.resolve(record: record, in: context)
        XCTAssertEqual(
            albumResolution,
            .photo(localIdentifier: "album-first", role: .albumFirst)
        )
        XCTAssertEqual(
            record.photos.first(where: { $0.localIdentifier == "specified" })?.lastAvailability,
            .unavailable
        )
        XCTAssertEqual(
            record.photos.first(where: { $0.localIdentifier == "album-first" })?.lastAvailability,
            .available
        )

        photoLibrary.availableIdentifiers = []
        let generatedResolution = await resolver.resolve(record: record, in: context)
        XCTAssertEqual(
            generatedResolution,
            .generated(
                GeneratedCoverDescriptor(
                    title: "Three Tier Cover",
                    seed: 42,
                    paletteVersion: .current
                )
            )
        )
        XCTAssertEqual(
            record.photos.first(where: { $0.localIdentifier == "album-first" })?.lastAvailability,
            .unavailable
        )
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<PhotoReferenceRecord>()), 2)
    }

    func testPasteboardDetectionDoesNotReadAndPasteCreatesSpecifiedReference() async throws {
        let pasteboard = CoverChainPasteboard(image: makeTestImage())
        let photoLibrary = CoverChainPhotoLibrary(
            availableIdentifiers: ["pasted-photo"],
            savedIdentifier: "pasted-photo"
        )
        let coordinator = PasteboardCoverCoordinator(
            pasteboard: pasteboard,
            photoLibrary: photoLibrary
        )

        XCTAssertTrue(coordinator.detectImageWithoutReading())
        XCTAssertEqual(pasteboard.readCount, 0)

        let pastedMaterial = try await coordinator.pasteImageAsCoverAfterUserAction()
        let material = try XCTUnwrap(pastedMaterial)
        XCTAssertEqual(pasteboard.readCount, 1)
        XCTAssertEqual(photoLibrary.saveCount, 1)

        var draft = ManualExhibitionDraft()
        draft.title = "Pasted Cover"
        draft.venueName = "Paste Museum"
        draft.applyPastedCover(material)

        XCTAssertEqual(draft.coverPhotoIdentifier, "pasted-photo")
        XCTAssertEqual(draft.photos.map(\.localIdentifier), ["pasted-photo"])
        XCTAssertEqual(draft.photos.first?.sortOrder, 0)

        let container = try AppModelContainer.make(inMemory: true)
        let record = try ExhibitionCreationService(context: container.mainContext).save(
            draft.creationInput,
            ingestionState: .complete
        )
        XCTAssertEqual(record.coverPhotoIdentifier, "pasted-photo")
        XCTAssertEqual(record.photos.first?.localIdentifier, "pasted-photo")
    }

    func testRerollChangesSeedAndSurvivesDiskReopen() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "CoverChainTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appending(path: "cover-chain.store")

        var draft = ManualExhibitionDraft()
        draft.title = "Persistent Reroll"
        draft.venueName = "Seed Gallery"
        draft.generatedCoverSeed = 77
        draft.rerollGeneratedCover(using: { 77 })
        XCTAssertEqual(draft.generatedCoverSeed, 78)

        do {
            let container = try AppModelContainer.make(storeURL: storeURL)
            try ExhibitionCreationService(context: container.mainContext).save(
                draft.creationInput,
                ingestionState: .complete
            )
        }

        let reopened = try AppModelContainer.make(storeURL: storeURL)
        let records = try reopened.mainContext.fetch(FetchDescriptor<ExhibitionRecord>())
        XCTAssertEqual(records.first?.generatedCover?.seed, 78)
    }

    func testConfirmationAndHistoryUseTheSameResolverInputAndResult() async throws {
        var draft = ManualExhibitionDraft()
        draft.title = "One Resolver"
        draft.venueName = "Shared Gallery"
        draft.generatedCoverSeed = 909
        draft.photos = [
            PhotoReferenceInput(
                localIdentifier: "shared-first",
                capturedAt: nil,
                sortOrder: 0,
                lastAvailability: .available
            ),
        ]

        let container = try AppModelContainer.make(inMemory: true)
        let record = try ExhibitionCreationService(context: container.mainContext).save(
            draft.creationInput,
            ingestionState: .complete
        )
        let persistedInput = CoverResolutionInput(record: record)
        XCTAssertEqual(draft.coverResolutionInput, persistedInput)

        let photoLibrary = CoverChainPhotoLibrary(
            availableIdentifiers: ["shared-first"]
        )
        let resolver = CoverSourceResolver(photoLibrary: photoLibrary)
        let confirmationResolution = await resolver.resolve(draft.coverResolutionInput)
        let historyResolution = await resolver.resolve(persistedInput)

        XCTAssertEqual(confirmationResolution.source, historyResolution.source)
        XCTAssertEqual(
            confirmationResolution.source,
            .photo(localIdentifier: "shared-first", role: .albumFirst)
        )
        XCTAssertEqual(
            CoverViewportPolicy.cardAspectRatio,
            4.0 / 3.0,
            accuracy: 0.000_001
        )
    }

    private func makeTestImage() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { context in
            UIColor.systemBlue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        }
    }
}

@MainActor
private final class CoverChainPasteboard: ImagePasteboardServing {
    private let storedImage: UIImage?
    private(set) var readCount = 0

    init(image: UIImage?) {
        storedImage = image
    }

    func containsImageWithoutReading() -> Bool {
        storedImage != nil
    }

    func imageAfterUserAction() -> UIImage? {
        readCount += 1
        return storedImage
    }
}

@MainActor
private final class CoverChainPhotoLibrary: PhotoLibraryServing {
    var availableIdentifiers: Set<String>
    private let savedIdentifier: String
    private(set) var saveCount = 0

    init(
        availableIdentifiers: Set<String>,
        savedIdentifier: String = "saved-photo"
    ) {
        self.availableIdentifiers = availableIdentifiers
        self.savedIdentifier = savedIdentifier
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

    func metadata(for localIdentifiers: [String]) async -> [PhotoAssetMetadata] {
        localIdentifiers
            .filter(availableIdentifiers.contains)
            .map { PhotoAssetMetadata(localIdentifier: $0, creationDate: nil) }
    }

    func thumbnail(for localIdentifier: String, targetSize: CGSize) async -> UIImage? {
        guard availableIdentifiers.contains(localIdentifier) else { return nil }
        return UIGraphicsImageRenderer(size: targetSize).image { context in
            UIColor.systemBlue.setFill()
            context.fill(CGRect(origin: .zero, size: targetSize))
        }
    }

    func originalImageData(for localIdentifier: String) async throws -> Data {
        Data()
    }

    func isAssetAvailable(_ localIdentifier: String) async -> Bool {
        availableIdentifiers.contains(localIdentifier)
    }

    func presentLimitedLibraryPicker() async throws {}

    func saveCapturedImage(_ image: UIImage) async throws -> PhotoAssetMetadata {
        saveCount += 1
        availableIdentifiers.insert(savedIdentifier)
        return PhotoAssetMetadata(localIdentifier: savedIdentifier, creationDate: .now)
    }
}
