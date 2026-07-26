import ExhibitionPosterLayout
import Foundation
import SwiftData

enum HangingWallFeaturedRule: Equatable {
    case highestRating

    @MainActor
    func recordID(in records: [ExhibitionRecord]) -> UUID? {
        switch self {
        case .highestRating:
            guard let highestRating = records.compactMap(\.rating).max() else {
                return nil
            }
            return records.first(where: { $0.rating == highestRating })?.id
        }
    }
}

struct ExhibitionWallEntry: Identifiable {
    let recordID: UUID
    let displayTitle: String
    let source: ResolvedCoverSource
    let item: HangingWallItem<UUID>

    var id: UUID { recordID }
}

@MainActor
struct HangingWallRecordAdapter {
    let photoLibrary: any PhotoLibraryServing
    var featuredRule: HangingWallFeaturedRule = .highestRating

    func entries(
        from orderedRecords: [ExhibitionRecord],
        in context: ModelContext
    ) async -> [ExhibitionWallEntry] {
        let featuredRecordID = featuredRule.recordID(in: orderedRecords)
        let resolver = CoverSourceResolver(photoLibrary: photoLibrary)
        var resolved: [(record: ExhibitionRecord, source: ResolvedCoverSource)] = []

        for record in orderedRecords {
            guard !Task.isCancelled else { return [] }
            let source = await resolver.resolve(record: record, in: context)
            resolved.append((record, source))
        }

        let photoIdentifiers: [String] = resolved.compactMap { pair in
            guard case let .photo(localIdentifier, _) = pair.source else {
                return nil
            }
            return localIdentifier
        }
        let metadata = await photoLibrary.metadata(
            for: Array(Set(photoIdentifiers)).sorted()
        )
        let metadataByIdentifier: [String: PhotoAssetMetadata] = Dictionary(
            uniqueKeysWithValues: metadata.map { ($0.localIdentifier, $0) }
        )

        return resolved.map { pair in
            let displayAspectRatio: Double
            switch pair.source {
            case let .photo(localIdentifier, _):
                displayAspectRatio = metadataByIdentifier[localIdentifier]?
                    .displayAspectRatio
                    ?? HangingWallDisplayPolicy.generatedCoverAspectRatio
            case .generated:
                displayAspectRatio = HangingWallDisplayPolicy.generatedCoverAspectRatio
            }

            return ExhibitionWallEntry(
                recordID: pair.record.id,
                displayTitle: pair.record.title.isEmpty
                    ? "未命名展覽"
                    : pair.record.title,
                source: pair.source,
                item: HangingWallItem(
                    id: pair.record.id,
                    displayAspectRatio: displayAspectRatio,
                    isFeatured: pair.record.id == featuredRecordID
                )
            )
        }
    }
}

enum YearWallIntroduction {
    @MainActor
    static func text(year: Int, records: [ExhibitionRecord]) -> String {
        let venueCounts = Dictionary(
            grouping: records.compactMap(\.venue)
        ) { $0.normalizedKey }
        let frequentVenue = venueCounts.values
            .compactMap { venues -> (name: String, count: Int)? in
                guard let venue = venues.first else { return nil }
                return (venue.canonicalName, venues.count)
            }
            .sorted {
                if $0.count == $1.count {
                    return $0.name.localizedStandardCompare($1.name)
                        == .orderedAscending
                }
                return $0.count > $1.count
            }
            .first

        if let frequentVenue {
            return "\(year) 年共記錄 \(records.count) 個展覽，最常去 \(frequentVenue.name)（\(frequentVenue.count) 次）。"
        }
        return "\(year) 年共記錄 \(records.count) 個展覽。"
    }
}
