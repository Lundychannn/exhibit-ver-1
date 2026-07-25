import Foundation
import SwiftData

struct VenueAutocompleteSuggestion: Equatable, Identifiable, Sendable {
    let canonicalName: String
    let normalizedKey: String
    let usageCount: Int
    let lastUsedAt: Date?

    var id: String { normalizedKey }
}

@MainActor
struct VenueAutocompleteService {
    let context: ModelContext

    func suggestions(
        for query: String,
        limit: Int = 5
    ) throws -> [VenueAutocompleteSuggestion] {
        let venues = try context.fetch(FetchDescriptor<VenueRecord>())
        return Self.suggestions(in: venues, for: query, limit: limit)
    }

    static func suggestions(
        in venues: [VenueRecord],
        for query: String,
        limit: Int = 5
    ) -> [VenueAutocompleteSuggestion] {
        let queryKey = RecordNormalization.key(query)
        guard !queryKey.isEmpty, limit > 0 else { return [] }

        return venues
            .filter { venue in
                let keys = [venue.normalizedKey]
                    + venue.aliases.map(RecordNormalization.key)
                return keys.contains {
                    $0.hasPrefix(queryKey) || $0.contains(queryKey)
                }
            }
            .sorted { lhs, rhs in
                if lhs.usageCount != rhs.usageCount {
                    return lhs.usageCount > rhs.usageCount
                }
                let lhsLastUsed = lhs.lastUsedAt ?? .distantPast
                let rhsLastUsed = rhs.lastUsedAt ?? .distantPast
                if lhsLastUsed != rhsLastUsed {
                    return lhsLastUsed > rhsLastUsed
                }
                return lhs.canonicalName.localizedStandardCompare(rhs.canonicalName)
                    == .orderedAscending
            }
            .prefix(limit)
            .map {
                VenueAutocompleteSuggestion(
                    canonicalName: $0.canonicalName,
                    normalizedKey: $0.normalizedKey,
                    usageCount: $0.usageCount,
                    lastUsedAt: $0.lastUsedAt
                )
            }
    }
}
