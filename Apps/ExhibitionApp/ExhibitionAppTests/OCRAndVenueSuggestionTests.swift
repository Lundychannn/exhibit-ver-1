import CoreGraphics
import Foundation
import UIKit
import XCTest
@testable import ExhibitionApp

@MainActor
final class OCRAndVenueSuggestionTests: XCTestCase {
    func testMockRecognitionRanksLargeTopTextAndLimitsCandidates() async {
        let blocks = [
            OCRTextBlock(
                text: "Small footer",
                boundingBox: CGRect(x: 0.1, y: 0.05, width: 0.2, height: 0.03),
                confidence: 0.95
            ),
            OCRTextBlock(
                text: "ART MUSEUM",
                boundingBox: CGRect(x: 0.08, y: 0.72, width: 0.82, height: 0.18),
                confidence: 0.98
            ),
            OCRTextBlock(
                text: "City Gallery",
                boundingBox: CGRect(x: 0.1, y: 0.48, width: 0.3, height: 0.05),
                confidence: 0.96
            ),
            OCRTextBlock(
                text: "One",
                boundingBox: CGRect(x: 0.1, y: 0.4, width: 0.2, height: 0.04),
                confidence: 0.9
            ),
            OCRTextBlock(
                text: "Two",
                boundingBox: CGRect(x: 0.1, y: 0.3, width: 0.2, height: 0.04),
                confidence: 0.9
            ),
            OCRTextBlock(
                text: "Three",
                boundingBox: CGRect(x: 0.1, y: 0.2, width: 0.2, height: 0.04),
                confidence: 0.9
            ),
            OCRTextBlock(
                text: "Four",
                boundingBox: CGRect(x: 0.1, y: 0.1, width: 0.2, height: 0.04),
                confidence: 0.9
            ),
        ]
        let pipeline = OCRCandidatePipeline(
            recognizer: MockTextRecognizer(blocks: blocks),
            candidateLimit: 5
        )

        let candidates = await pipeline.candidates(from: [Data([0x01])])

        XCTAssertEqual(candidates.title.first, "ART MUSEUM")
        XCTAssertEqual(candidates.venue.first, "ART MUSEUM")
        XCTAssertEqual(candidates.title.count, 5)
        XCTAssertEqual(candidates.venue.count, 5)
    }

    func testTappedSuggestionsFillFieldsAndRemainEditable() {
        var draft = ManualExhibitionDraft()

        draft.applySuggestion("Future Forms", to: .title)
        draft.title.append(" — Edited")
        draft.applySuggestion("Harbour Museum", to: .venue)
        draft.venueName = "Harbour Museum Annex"

        XCTAssertEqual(draft.title, "Future Forms — Edited")
        XCTAssertEqual(draft.venueName, "Harbour Museum Annex")
    }

    func testZeroAndFailedRecognitionProduceNoCandidates() async {
        let emptyCandidates = await OCRCandidatePipeline(
            recognizer: MockTextRecognizer(blocks: [])
        ).candidates(from: [Data([0x01])])
        let failedCandidates = await OCRCandidatePipeline(
            recognizer: MockTextRecognizer(
                blocks: [],
                error: .recognitionFailed
            )
        ).candidates(from: [Data([0x02])])

        XCTAssertEqual(emptyCandidates, .empty)
        XCTAssertEqual(failedCandidates, .empty)
    }

    func testAssetOCRStartsWithoutBlockingAndPublishesCandidatesLater() async throws {
        let block = OCRTextBlock(
            text: "ASYNC EXHIBITION",
            boundingBox: CGRect(x: 0.1, y: 0.7, width: 0.8, height: 0.15),
            confidence: 0.99
        )
        let assistance = ManualEntryAssistance(
            photoLibrary: MockOCRPhotoLibrary(imageData: Data([0x01])),
            textRecognizer: MockTextRecognizer(
                blocks: [block],
                delayMilliseconds: 120
            )
        )

        assistance.recognizeAssets(["asset"])

        XCTAssertEqual(assistance.ocrCandidates, .empty)
        try await Task.sleep(for: .milliseconds(250))
        XCTAssertEqual(assistance.ocrCandidates.title.first, "ASYNC EXHIBITION")
    }

    func testVenueAutocompleteMatchesNormalizedCanonicalAndAliasAndSorts() {
        let older = Date(timeIntervalSince1970: 100)
        let newer = Date(timeIntervalSince1970: 200)
        let venues = [
            VenueRecord(
                canonicalName: "Light House",
                normalizedKey: RecordNormalization.key("Light House"),
                aliases: ["Harbour Museum"],
                usageCount: 8,
                lastUsedAt: older
            ),
            VenueRecord(
                canonicalName: "Musée Lumière",
                normalizedKey: RecordNormalization.key("Musée Lumière"),
                usageCount: 4,
                lastUsedAt: newer
            ),
            VenueRecord(
                canonicalName: "Museum of Tomorrow",
                normalizedKey: RecordNormalization.key("Museum of Tomorrow"),
                usageCount: 8,
                lastUsedAt: newer
            ),
        ]

        let museumMatches = VenueAutocompleteService.suggestions(
            in: venues,
            for: "museum"
        )
        let normalizedMatch = VenueAutocompleteService.suggestions(
            in: venues,
            for: "musee"
        )
        let noMatch = VenueAutocompleteService.suggestions(
            in: venues,
            for: "theatre"
        )

        XCTAssertEqual(
            museumMatches.map(\.canonicalName),
            ["Museum of Tomorrow", "Light House"]
        )
        XCTAssertEqual(normalizedMatch.map(\.canonicalName), ["Musée Lumière"])
        XCTAssertTrue(noMatch.isEmpty)
    }

    func testVisionServiceDeclaresRequiredRecognitionLanguages() {
        XCTAssertEqual(
            Set(VisionTextRecognitionService.preferredRecognitionLanguages),
            Set(["zh-Hant", "zh-Hans", "en-US", "ja-JP", "ko-KR"])
        )
    }

    func testProductionVisionServiceRecognizesRenderedText() async throws {
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: 1_200, height: 800)
        )
        let image = renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1_200, height: 800))
            ("ART MUSEUM" as NSString).draw(
                at: CGPoint(x: 80, y: 180),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 150, weight: .black),
                    .foregroundColor: UIColor.black,
                ]
            )
        }
        let data = try XCTUnwrap(image.pngData())

        let candidates = await OCRCandidatePipeline(
            recognizer: VisionTextRecognitionService()
        ).candidates(from: [data])

        XCTAssertTrue(
            candidates.title.contains {
                RecordNormalization.key($0).contains("art museum")
            }
        )
    }

    func testProductionVisionServiceIsSilentForBlankImage() async {
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: 1_200, height: 800)
        )
        let image = renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1_200, height: 800))
        }
        let data = image.pngData() ?? Data()

        let candidates = await OCRCandidatePipeline(
            recognizer: VisionTextRecognitionService()
        ).candidates(from: [data])

        XCTAssertEqual(candidates, .empty)
    }
}

private struct MockTextRecognizer: TextRecognitionServing {
    enum MockError: Error, Sendable {
        case recognitionFailed
    }

    let blocks: [OCRTextBlock]
    var error: MockError?
    var delayMilliseconds: Int

    init(
        blocks: [OCRTextBlock],
        error: MockError? = nil,
        delayMilliseconds: Int = 0
    ) {
        self.blocks = blocks
        self.error = error
        self.delayMilliseconds = delayMilliseconds
    }

    func recognizeText(in imageData: Data) async throws -> [OCRTextBlock] {
        if delayMilliseconds > 0 {
            try await Task.sleep(for: .milliseconds(delayMilliseconds))
        }
        if let error {
            throw error
        }
        return blocks
    }
}

@MainActor
private final class MockOCRPhotoLibrary: PhotoLibraryServing {
    let imageData: Data

    init(imageData: Data) {
        self.imageData = imageData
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
        localIdentifiers.map {
            PhotoAssetMetadata(localIdentifier: $0, creationDate: nil)
        }
    }

    func thumbnail(
        for localIdentifier: String,
        targetSize: CGSize
    ) async -> UIImage? {
        nil
    }

    func originalImageData(for localIdentifier: String) async throws -> Data {
        imageData
    }

    func isAssetAvailable(_ localIdentifier: String) async -> Bool {
        true
    }

    func presentLimitedLibraryPicker() async throws {}

    func saveCapturedImage(_ image: UIImage) async throws -> PhotoAssetMetadata {
        PhotoAssetMetadata(localIdentifier: "captured", creationDate: .now)
    }
}
