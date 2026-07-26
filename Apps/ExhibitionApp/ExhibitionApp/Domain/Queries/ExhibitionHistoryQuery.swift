import Foundation
import SwiftData

struct ExhibitionHistoryFilter: Equatable {
    var statuses: Set<ExhibitionStatus> = []
    var venueKeys: Set<String> = []
    var ratings: Set<Int> = []

    var isActive: Bool {
        !statuses.isEmpty || !venueKeys.isEmpty || !ratings.isEmpty
    }

    var activeCategoryCount: Int {
        (statuses.isEmpty ? 0 : 1)
            + (venueKeys.isEmpty ? 0 : 1)
            + (ratings.isEmpty ? 0 : 1)
    }

    mutating func clear() {
        statuses.removeAll()
        venueKeys.removeAll()
        ratings.removeAll()
    }
}

struct ExhibitionVenueFilterOption: Identifiable, Equatable {
    let normalizedKey: String
    let displayName: String
    let recordCount: Int

    var id: String { normalizedKey }
}

enum ExhibitionHistoryGroupID: Hashable, Identifiable {
    case wantToSee
    case month(year: Int, month: Int)
    case year(Int)

    var id: Self { self }

    var year: Int? {
        switch self {
        case .wantToSee:
            nil
        case let .month(year, _), let .year(year):
            year
        }
    }
}

struct ExhibitionHistoryGroup: Identifiable {
    let id: ExhibitionHistoryGroupID
    let records: [ExhibitionRecord]
}

struct ExhibitionHistoryQueryResult {
    let orderedRecords: [ExhibitionRecord]
    let groups: [ExhibitionHistoryGroup]
    let recordsByYear: [Int: [ExhibitionRecord]]

    var years: [Int] {
        recordsByYear.keys.sorted(by: >)
    }

    func orderedRecords(forYear year: Int) -> [ExhibitionRecord] {
        recordsByYear[year] ?? []
    }

    func firstGroupID(forYear year: Int) -> ExhibitionHistoryGroupID? {
        groups.first(where: { $0.id.year == year })?.id
    }
}

enum ExhibitionHistoryQuery {
    static func descriptor() -> FetchDescriptor<ExhibitionRecord> {
        FetchDescriptor(
            sortBy: [
                SortDescriptor(\ExhibitionRecord.createdAt, order: .reverse),
            ]
        )
    }

    @MainActor
    static func result(
        records: [ExhibitionRecord],
        filter: ExhibitionHistoryFilter = ExhibitionHistoryFilter(),
        searchText: String = "",
        referenceDate: Date = .now,
        calendar: Calendar = .autoupdatingCurrent
    ) -> ExhibitionHistoryQueryResult {
        let filtered = filteredRecords(
            records,
            filter: filter,
            searchText: searchText
        )
        let groups = groupedRecords(
            filtered,
            referenceDate: referenceDate,
            calendar: calendar
        )
        let recordsByYear = Dictionary(
            uniqueKeysWithValues: Set(
                filtered.compactMap { record in
                    guard record.status == .visited,
                          let visitDate = record.visitDate else {
                        return nil
                    }
                    return calendar.component(.year, from: visitDate)
                }
            ).map { year in
                (
                    year,
                    orderedRecords(
                        forYear: year,
                        from: filtered,
                        calendar: calendar
                    )
                )
            }
        )

        return ExhibitionHistoryQueryResult(
            orderedRecords: filtered,
            groups: groups,
            recordsByYear: recordsByYear
        )
    }

    @MainActor
    static func filteredRecords(
        _ records: [ExhibitionRecord],
        filter: ExhibitionHistoryFilter,
        searchText: String
    ) -> [ExhibitionRecord] {
        let searchKey = RecordNormalization.key(searchText)

        return records
            .filter { record in
                if !filter.statuses.isEmpty,
                   !filter.statuses.contains(record.status) {
                    return false
                }

                if !filter.venueKeys.isEmpty {
                    guard let venueKey = record.venue?.normalizedKey,
                          filter.venueKeys.contains(venueKey) else {
                        return false
                    }
                }

                if !filter.ratings.isEmpty {
                    guard let rating = record.rating,
                          filter.ratings.contains(rating) else {
                        return false
                    }
                }

                guard !searchKey.isEmpty else { return true }
                if RecordNormalization.key(record.title).contains(searchKey) {
                    return true
                }
                guard let venue = record.venue else { return false }
                return venue.normalizedKey.contains(searchKey)
                    || venue.aliases.contains {
                        RecordNormalization.key($0).contains(searchKey)
                    }
            }
            .sorted(by: newestFirst)
    }

    @MainActor
    static func orderedRecords(
        forYear year: Int,
        from records: [ExhibitionRecord],
        calendar: Calendar = .autoupdatingCurrent
    ) -> [ExhibitionRecord] {
        records
            .filter { record in
                guard record.status == .visited,
                      let visitDate = record.visitDate else {
                    return false
                }
                return calendar.component(.year, from: visitDate) == year
            }
            .sorted(by: chronological)
    }

    @MainActor
    static func venueOptions(
        from records: [ExhibitionRecord]
    ) -> [ExhibitionVenueFilterOption] {
        let venues = Dictionary(grouping: records.compactMap(\.venue)) {
            $0.normalizedKey
        }

        return venues.values
            .compactMap { matchingVenues in
                guard let venue = matchingVenues.first else { return nil }
                return ExhibitionVenueFilterOption(
                    normalizedKey: venue.normalizedKey,
                    displayName: venue.canonicalName,
                    recordCount: matchingVenues.count
                )
            }
            .sorted {
                if $0.recordCount == $1.recordCount {
                    return $0.displayName.localizedStandardCompare($1.displayName)
                        == .orderedAscending
                }
                return $0.recordCount > $1.recordCount
            }
    }

    static func recentMonthBoundary(
        referenceDate: Date,
        calendar: Calendar
    ) -> Date {
        let components = calendar.dateComponents(
            [.year, .month],
            from: referenceDate
        )
        let currentMonthStart = calendar.date(from: components) ?? referenceDate
        return calendar.date(
            byAdding: .month,
            value: -11,
            to: currentMonthStart
        ) ?? currentMonthStart
    }

    @MainActor
    private static func groupedRecords(
        _ records: [ExhibitionRecord],
        referenceDate: Date,
        calendar: Calendar
    ) -> [ExhibitionHistoryGroup] {
        let boundary = recentMonthBoundary(
            referenceDate: referenceDate,
            calendar: calendar
        )
        let buckets = Dictionary(grouping: records) { record in
            groupID(for: record, boundary: boundary, calendar: calendar)
        }

        return buckets
            .map { id, matchingRecords in
                ExhibitionHistoryGroup(
                    id: id,
                    records: matchingRecords.sorted(by: newestFirst)
                )
            }
            .sorted {
                groupSortDate(for: $0.id, calendar: calendar)
                    > groupSortDate(for: $1.id, calendar: calendar)
            }
    }

    @MainActor
    private static func groupID(
        for record: ExhibitionRecord,
        boundary: Date,
        calendar: Calendar
    ) -> ExhibitionHistoryGroupID {
        guard record.status != .wantToSee,
              let visitDate = record.visitDate else {
            return .wantToSee
        }
        let components = calendar.dateComponents(
            [.year, .month],
            from: visitDate
        )
        let year = components.year ?? 1
        if visitDate >= boundary {
            return .month(year: year, month: components.month ?? 1)
        }
        return .year(year)
    }

    private static func groupSortDate(
        for id: ExhibitionHistoryGroupID,
        calendar: Calendar
    ) -> Date {
        switch id {
        case .wantToSee:
            .distantFuture
        case let .month(year, month):
            calendar.date(
                from: DateComponents(year: year, month: month)
            ) ?? .distantPast
        case let .year(year):
            calendar.date(from: DateComponents(year: year)) ?? .distantPast
        }
    }

    @MainActor
    private static func newestFirst(
        _ lhs: ExhibitionRecord,
        _ rhs: ExhibitionRecord
    ) -> Bool {
        let lhsIsUndated = lhs.status == .wantToSee || lhs.visitDate == nil
        let rhsIsUndated = rhs.status == .wantToSee || rhs.visitDate == nil
        if lhsIsUndated != rhsIsUndated {
            return lhsIsUndated
        }

        let lhsDate = lhs.visitDate ?? lhs.updatedAt
        let rhsDate = rhs.visitDate ?? rhs.updatedAt
        if lhsDate != rhsDate {
            return lhsDate > rhsDate
        }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    @MainActor
    private static func chronological(
        _ lhs: ExhibitionRecord,
        _ rhs: ExhibitionRecord
    ) -> Bool {
        guard let lhsDate = lhs.visitDate,
              let rhsDate = rhs.visitDate else {
            return lhs.id.uuidString < rhs.id.uuidString
        }
        if lhsDate != rhsDate {
            return lhsDate < rhsDate
        }
        return lhs.id.uuidString < rhs.id.uuidString
    }
}
