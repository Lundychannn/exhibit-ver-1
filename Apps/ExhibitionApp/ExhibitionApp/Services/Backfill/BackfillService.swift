import Foundation

struct BackfillPhotoGroup: Equatable, Identifiable, Sendable {
    let day: Date
    let assets: [PhotoAssetMetadata]

    var id: Date { day }
}

enum BackfillPhotoGrouper {
    static func groups(
        from assets: [PhotoAssetMetadata],
        calendar: Calendar = .current
    ) -> [BackfillPhotoGroup] {
        let datedAssets = assets.compactMap { asset -> (Date, PhotoAssetMetadata)? in
            guard let creationDate = asset.creationDate else { return nil }
            return (calendar.startOfDay(for: creationDate), asset)
        }
        let buckets = Dictionary(grouping: datedAssets, by: \.0)

        return buckets
            .map { day, elements in
                BackfillPhotoGroup(
                    day: day,
                    assets: elements
                        .map(\.1)
                        .sorted(by: assetOrdering)
                )
            }
            .sorted { $0.day < $1.day }
    }

    private static func assetOrdering(
        _ lhs: PhotoAssetMetadata,
        _ rhs: PhotoAssetMetadata
    ) -> Bool {
        let lhsDate = lhs.creationDate ?? .distantFuture
        let rhsDate = rhs.creationDate ?? .distantFuture
        if lhsDate == rhsDate {
            return lhs.localIdentifier < rhs.localIdentifier
        }
        return lhsDate < rhsDate
    }
}

struct BackfillGroupDraft: Equatable, Sendable {
    var title = ""
    var venueName = ""
}

enum BackfillGroupCreationMapper {
    static func ingestionState(for draft: BackfillGroupDraft) -> IngestionState {
        let hasTitle = !RecordNormalization.key(draft.title).isEmpty
        let hasVenue = !RecordNormalization.key(draft.venueName).isEmpty
        return hasTitle && hasVenue ? .complete : .needsReview
    }

    static func input(
        for group: BackfillPhotoGroup,
        draft: BackfillGroupDraft
    ) -> ExhibitionCreationInput {
        ExhibitionCreationInput(
            title: draft.title,
            visitDate: group.day,
            status: .visited,
            venueName: draft.venueName,
            photos: group.assets.enumerated().map { index, asset in
                PhotoReferenceInput(
                    localIdentifier: asset.localIdentifier,
                    capturedAt: asset.creationDate,
                    sortOrder: index,
                    lastAvailability: .available
                )
            }
        )
    }
}

enum BackfillEntryPolicy {
    static func isVisible(
        for authorization: PhotoLibraryAuthorizationStatus
    ) -> Bool {
        authorization != .denied
    }

    static func showsLimitedLibraryManagement(
        for authorization: PhotoLibraryAuthorizationStatus
    ) -> Bool {
        authorization == .limited
    }
}

enum BackfillOnboardingPreference {
    static let didRespondKey = "history.backfill-onboarding.did-respond"

    static func shouldOffer(
        recordCount: Int,
        didRespond: Bool,
        authorization: PhotoLibraryAuthorizationStatus
    ) -> Bool {
        recordCount == 0
            && !didRespond
            && BackfillEntryPolicy.isVisible(for: authorization)
    }

    static func markResponded(in defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: didRespondKey)
    }

    static func hasResponded(in defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: didRespondKey)
    }
}
