import Photos
import PhotosUI
import Synchronization
import UIKit

@MainActor
final class PhotoKitLibraryService: PhotoLibraryServing {
    private let photoLibrary: PHPhotoLibrary
    private let imageManager: PHImageManager

    init(
        photoLibrary: PHPhotoLibrary = .shared(),
        imageManager: PHImageManager = .default()
    ) {
        self.photoLibrary = photoLibrary
        self.imageManager = imageManager
    }

    func authorizationStatus(
        for accessLevel: PhotoLibraryAccessLevel
    ) -> PhotoLibraryAuthorizationStatus {
        Self.map(PHPhotoLibrary.authorizationStatus(for: accessLevel.photoKitValue))
    }

    func requestAuthorization(
        for accessLevel: PhotoLibraryAccessLevel
    ) async -> PhotoLibraryAuthorizationStatus {
        let status = await PHPhotoLibrary.requestAuthorization(for: accessLevel.photoKitValue)
        return Self.map(status)
    }

    func metadata(for localIdentifiers: [String]) async -> [PhotoAssetMetadata] {
        guard !localIdentifiers.isEmpty else { return [] }

        let assets = PHAsset.fetchAssets(
            withLocalIdentifiers: localIdentifiers,
            options: nil
        )
        var metadataByIdentifier: [String: PhotoAssetMetadata] = [:]
        assets.enumerateObjects { asset, _, _ in
            metadataByIdentifier[asset.localIdentifier] = PhotoAssetMetadata(
                localIdentifier: asset.localIdentifier,
                creationDate: asset.creationDate
            )
        }
        return localIdentifiers.compactMap { metadataByIdentifier[$0] }
    }

    func thumbnail(
        for localIdentifier: String,
        targetSize: CGSize
    ) async -> UIImage? {
        guard let asset = asset(for: localIdentifier) else { return nil }

        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true

        return await withCheckedContinuation { continuation in
            imageManager.requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: .aspectFill,
                options: options
            ) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }

    func originalImageData(for localIdentifier: String) async throws -> Data {
        guard let asset = asset(for: localIdentifier) else {
            throw PhotoLibraryServiceError.assetUnavailable(localIdentifier)
        }

        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.version = .original
        options.isNetworkAccessAllowed = true

        return try await withCheckedThrowingContinuation { continuation in
            imageManager.requestImageDataAndOrientation(
                for: asset,
                options: options
            ) { data, _, _, _ in
                guard let data else {
                    continuation.resume(
                        throwing: PhotoLibraryServiceError.imageDataUnavailable(localIdentifier)
                    )
                    return
                }
                continuation.resume(returning: data)
            }
        }
    }

    func isAssetAvailable(_ localIdentifier: String) async -> Bool {
        asset(for: localIdentifier) != nil
    }

    func presentLimitedLibraryPicker() async throws {
        guard authorizationStatus(for: .readWrite) == .limited,
              let presenter = activePresenter() else {
            throw PhotoLibraryServiceError.cannotPresentLimitedLibraryPicker
        }

        await withCheckedContinuation { continuation in
            photoLibrary.presentLimitedLibraryPicker(from: presenter) { _ in
                continuation.resume()
            }
        }
    }

    func saveCapturedImage(_ image: UIImage) async throws -> PhotoAssetMetadata {
        guard await requestAuthorization(for: .addOnly) != .denied else {
            throw PhotoLibraryServiceError.accessDenied
        }

        let creationDate = Date.now
        let identifier = try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<String, any Error>) in
            let placeholderIdentifier = Mutex<String?>(nil)
            photoLibrary.performChanges {
                let request = PHAssetChangeRequest.creationRequestForAsset(from: image)
                request.creationDate = creationDate
                placeholderIdentifier.withLock {
                    $0 = request.placeholderForCreatedAsset?.localIdentifier
                }
            } completionHandler: { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    let identifier = placeholderIdentifier.withLock { $0 }
                    if success, let identifier {
                        continuation.resume(returning: identifier)
                    } else {
                        continuation.resume(
                            throwing: PhotoLibraryServiceError.assetCreationFailed
                        )
                    }
                }
            }
        }

        let fetchedMetadata = await metadata(for: [identifier]).first
        return fetchedMetadata ?? PhotoAssetMetadata(
            localIdentifier: identifier,
            creationDate: creationDate
        )
    }

    private func asset(for localIdentifier: String) -> PHAsset? {
        PHAsset.fetchAssets(
            withLocalIdentifiers: [localIdentifier],
            options: nil
        ).firstObject
    }

    private static func map(_ status: PHAuthorizationStatus) -> PhotoLibraryAuthorizationStatus {
        switch status {
        case .authorized:
            .full
        case .limited:
            .limited
        case .denied, .restricted, .notDetermined:
            .denied
        @unknown default:
            .denied
        }
    }

    private func activePresenter() -> UIViewController? {
        let root = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .rootViewController
        return root.map(topPresenter(from:))
    }

    private func topPresenter(from viewController: UIViewController) -> UIViewController {
        if let presented = viewController.presentedViewController {
            return topPresenter(from: presented)
        }
        if let navigation = viewController as? UINavigationController,
           let visible = navigation.visibleViewController {
            return topPresenter(from: visible)
        }
        if let tabs = viewController as? UITabBarController,
           let selected = tabs.selectedViewController {
            return topPresenter(from: selected)
        }
        return viewController
    }
}

private extension PhotoLibraryAccessLevel {
    var photoKitValue: PHAccessLevel {
        switch self {
        case .readWrite: .readWrite
        case .addOnly: .addOnly
        }
    }
}
