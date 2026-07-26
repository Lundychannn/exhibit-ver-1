import ExhibitionPosterAppIntegration
import ExhibitionPosterLayout
import SwiftData
import SwiftUI

enum CoverPhotoRole: String, Equatable {
    case userSpecified
    case albumFirst

    var displayName: String {
        switch self {
        case .userSpecified:
            "指定照片"
        case .albumFirst:
            "相冊首圖"
        }
    }
}

struct GeneratedCoverDescriptor: Equatable {
    let title: String
    let seed: Int
    let paletteVersion: PosterPaletteVersion

    init(
        title: String,
        seed: Int,
        paletteVersion: PosterPaletteVersion
    ) {
        let normalizedTitle = RecordNormalization.displayText(title)
        self.title = normalizedTitle.isEmpty ? "未命名展覽" : normalizedTitle
        self.seed = seed
        self.paletteVersion = paletteVersion
    }
}

enum ResolvedCoverSource: Equatable {
    case photo(localIdentifier: String, role: CoverPhotoRole)
    case generated(GeneratedCoverDescriptor)

    var isGenerated: Bool {
        if case .generated = self {
            return true
        }
        return false
    }

    var displayName: String {
        switch self {
        case let .photo(_, role):
            role.displayName
        case .generated:
            "生成式封面"
        }
    }
}

struct CoverPhotoCandidate: Equatable, Hashable {
    let localIdentifier: String
    let sortOrder: Int
}

struct CoverResolutionInput: Equatable {
    let specifiedPhotoIdentifier: String?
    let photos: [CoverPhotoCandidate]
    let generatedCover: GeneratedCoverDescriptor

    init(
        specifiedPhotoIdentifier: String?,
        photos: [CoverPhotoCandidate],
        generatedCover: GeneratedCoverDescriptor
    ) {
        self.specifiedPhotoIdentifier = specifiedPhotoIdentifier
        self.photos = photos.sorted {
            if $0.sortOrder == $1.sortOrder {
                return $0.localIdentifier < $1.localIdentifier
            }
            return $0.sortOrder < $1.sortOrder
        }
        self.generatedCover = generatedCover
    }

    @MainActor
    init(record: ExhibitionRecord) {
        let descriptor: GeneratedCoverDescriptor
        if let generatedCover = record.generatedCover {
            descriptor = GeneratedCoverDescriptor(
                title: generatedCover.title,
                seed: generatedCover.seed,
                paletteVersion: generatedCover.paletteVersion
            )
        } else {
            descriptor = GeneratedCoverDescriptor(
                title: record.title,
                seed: 0,
                paletteVersion: .current
            )
        }

        self.init(
            specifiedPhotoIdentifier: record.coverPhotoIdentifier,
            photos: record.photos.map {
                CoverPhotoCandidate(
                    localIdentifier: $0.localIdentifier,
                    sortOrder: $0.sortOrder
                )
            },
            generatedCover: descriptor
        )
    }
}

struct CoverResolution: Equatable {
    let source: ResolvedCoverSource
    let availabilityUpdates: [String: PhotoAvailabilityStatus]
}

@MainActor
struct CoverSourceResolver {
    let photoLibrary: any PhotoLibraryServing

    func resolve(_ input: CoverResolutionInput) async -> CoverResolution {
        var updates: [String: PhotoAvailabilityStatus] = [:]

        if let specified = input.specifiedPhotoIdentifier {
            let available = await photoLibrary.isAssetAvailable(specified)
            updates[specified] = available ? .available : .unavailable
            if available {
                return CoverResolution(
                    source: .photo(
                        localIdentifier: specified,
                        role: .userSpecified
                    ),
                    availabilityUpdates: updates
                )
            }
        }

        if let albumFirst = input.photos.first(where: { $0.sortOrder == 0 }),
           albumFirst.localIdentifier != input.specifiedPhotoIdentifier {
            let available = await photoLibrary.isAssetAvailable(albumFirst.localIdentifier)
            updates[albumFirst.localIdentifier] = available ? .available : .unavailable
            if available {
                return CoverResolution(
                    source: .photo(
                        localIdentifier: albumFirst.localIdentifier,
                        role: .albumFirst
                    ),
                    availabilityUpdates: updates
                )
            }
        }

        return CoverResolution(
            source: .generated(input.generatedCover),
            availabilityUpdates: updates
        )
    }

    func resolve(
        record: ExhibitionRecord,
        in context: ModelContext
    ) async -> ResolvedCoverSource {
        let resolution = await resolve(CoverResolutionInput(record: record))
        var didChangeAvailability = false

        for reference in record.photos {
            guard let availability = resolution.availabilityUpdates[reference.localIdentifier],
                  reference.lastAvailability != availability else {
                continue
            }
            reference.lastAvailability = availability
            didChangeAvailability = true
        }

        if didChangeAvailability {
            try? context.save()
        }
        return resolution.source
    }
}

enum CoverViewportPolicy {
    static let cardAspectRatio = PosterAspectRatio.landscapeFourToThree.value
}

struct ResolvedCoverView: View {
    @Environment(\.displayScale) private var displayScale

    let source: ResolvedCoverSource
    let photoLibrary: any PhotoLibraryServing
    var targetSize = CGSize(width: 320, height: 240)

    @State private var image: UIImage?
    @State private var loadingIdentifier: String?

    var body: some View {
        Group {
            switch source {
            case let .photo(localIdentifier, _):
                photoCover(localIdentifier: localIdentifier)
            case let .generated(cover):
                ExhibitionPosterCard(
                    title: cover.title,
                    seed: cover.seed,
                    paletteVersion: cover.paletteVersion
                )
            }
        }
        .aspectRatio(CoverViewportPolicy.cardAspectRatio, contentMode: .fit)
        .clipped()
        .task(id: photoIdentifier) {
            await loadPhotoIfNeeded()
        }
        .accessibilityIdentifier("resolved-cover-\(source.displayName)")
    }

    @ViewBuilder
    private func photoCover(localIdentifier: String) -> some View {
        if let image, loadingIdentifier == localIdentifier {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            ContentUnavailableView {
                Label("照片不可用", systemImage: "photo.badge.exclamationmark")
            }
        }
    }

    private var photoIdentifier: String? {
        guard case let .photo(localIdentifier, _) = source else { return nil }
        return localIdentifier
    }

    private func loadPhotoIfNeeded() async {
        guard let photoIdentifier else {
            image = nil
            loadingIdentifier = nil
            return
        }

        image = nil
        loadingIdentifier = photoIdentifier
        image = await photoLibrary.thumbnail(
            for: photoIdentifier,
            targetSize: CGSize(
                width: targetSize.width * displayScale,
                height: targetSize.height * displayScale
            )
        )
    }
}

struct ExhibitionCoverThumbnail: View {
    @Environment(\.modelContext) private var modelContext

    let exhibition: ExhibitionRecord
    let photoLibrary: any PhotoLibraryServing
    var size = CGSize(width: 72, height: 54)

    @State private var source: ResolvedCoverSource?

    var body: some View {
        ResolvedCoverView(
            source: source ?? fallbackSource,
            photoLibrary: photoLibrary,
            targetSize: size
        )
        .frame(width: size.width, height: size.height)
        .task(id: resolutionInput) {
            source = await CoverSourceResolver(photoLibrary: photoLibrary)
                .resolve(record: exhibition, in: modelContext)
        }
    }

    private var resolutionInput: CoverResolutionInput {
        CoverResolutionInput(record: exhibition)
    }

    private var fallbackSource: ResolvedCoverSource {
        .generated(resolutionInput.generatedCover)
    }
}
