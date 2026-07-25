import SwiftData
import SwiftUI

struct AssetThumbnailView: View {
    @Environment(\.displayScale) private var displayScale
    @Environment(\.modelContext) private var modelContext

    let reference: PhotoReferenceRecord
    let photoLibrary: any PhotoLibraryServing
    var size: CGSize = CGSize(width: 88, height: 88)

    @State private var image: UIImage?
    @State private var didFinishLoading = false

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if didFinishLoading {
                unavailablePlaceholder
            } else {
                ProgressView()
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .task(id: reference.localIdentifier) {
            await load()
        }
    }

    private var unavailablePlaceholder: some View {
        ContentUnavailableView {
            Label("照片不可用", systemImage: "photo.badge.exclamationmark")
        }
        .accessibilityIdentifier("asset-thumbnail-unavailable")
    }

    private func load() async {
        defer { didFinishLoading = true }
        do {
            let isAvailable = try await PhotoReferenceAvailabilityUpdater.refresh(
                reference,
                using: photoLibrary,
                in: modelContext
            )
            guard isAvailable else { return }
            image = await photoLibrary.thumbnail(
                for: reference.localIdentifier,
                targetSize: CGSize(
                    width: size.width * displayScale,
                    height: size.height * displayScale
                )
            )
        } catch {
            image = nil
        }
    }
}
