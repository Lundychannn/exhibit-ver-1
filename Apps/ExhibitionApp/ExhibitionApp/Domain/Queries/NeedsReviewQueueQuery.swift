import Foundation
import SwiftData

enum NeedsReviewQueueQuery {
    static func descriptor() -> FetchDescriptor<ExhibitionRecord> {
        let needsReview = IngestionState.needsReview.rawValue
        return FetchDescriptor(
            predicate: #Predicate {
                $0.ingestionStateRawValue == needsReview
            },
            sortBy: [
                SortDescriptor(
                    \ExhibitionRecord.updatedAt,
                    order: .reverse
                ),
                SortDescriptor(
                    \ExhibitionRecord.createdAt,
                    order: .reverse
                ),
            ]
        )
    }

    @MainActor
    static func records(
        from records: [ExhibitionRecord]
    ) -> [ExhibitionRecord] {
        records
            .filter { $0.ingestionState == .needsReview }
            .sorted {
                if $0.updatedAt == $1.updatedAt {
                    return $0.createdAt > $1.createdAt
                }
                return $0.updatedAt > $1.updatedAt
            }
    }
}
