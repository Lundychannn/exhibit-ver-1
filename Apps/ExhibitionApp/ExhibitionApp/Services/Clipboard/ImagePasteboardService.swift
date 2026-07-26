import UIKit

@MainActor
protocol ImagePasteboardServing: AnyObject {
    func containsImageWithoutReading() -> Bool
    func imageAfterUserAction() -> UIImage?
}

@MainActor
final class SystemImagePasteboardService: ImagePasteboardServing {
    private let providedPasteboard: UIPasteboard?

    init(pasteboard: UIPasteboard? = nil) {
        providedPasteboard = pasteboard
    }

    func containsImageWithoutReading() -> Bool {
        #if targetEnvironment(simulator)
        false
        #else
        pasteboard.hasImages
        #endif
    }

    func imageAfterUserAction() -> UIImage? {
        pasteboard.image
    }

    private var pasteboard: UIPasteboard {
        providedPasteboard ?? .general
    }
}

struct PastedCoverMaterial: Equatable {
    let reference: PhotoReferenceInput
    let coverPhotoIdentifier: String
}

@MainActor
struct PasteboardCoverCoordinator {
    let pasteboard: any ImagePasteboardServing
    let photoLibrary: any PhotoLibraryServing

    func detectImageWithoutReading() -> Bool {
        pasteboard.containsImageWithoutReading()
    }

    func pasteImageAsCoverAfterUserAction() async throws -> PastedCoverMaterial? {
        guard let image = pasteboard.imageAfterUserAction() else { return nil }

        let metadata = try await photoLibrary.saveCapturedImage(image)
        let isAvailable = await photoLibrary.isAssetAvailable(metadata.localIdentifier)
        return PastedCoverMaterial(
            reference: PhotoReferenceInput(
                localIdentifier: metadata.localIdentifier,
                capturedAt: metadata.creationDate,
                sortOrder: 0,
                lastAvailability: isAvailable ? .available : .unknown
            ),
            coverPhotoIdentifier: metadata.localIdentifier
        )
    }
}
