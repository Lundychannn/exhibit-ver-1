import Foundation
import SwiftData

struct ExhibitionAnnualCount: Equatable, Identifiable {
    let year: Int
    let count: Int

    var id: Int { year }
}

struct ExhibitionVenueFrequency: Equatable, Identifiable {
    let normalizedKey: String
    let displayName: String
    let count: Int

    var id: String { normalizedKey }
}

struct ExhibitionMonthlyCount: Equatable, Identifiable {
    let monthStart: Date
    let count: Int

    var id: Date { monthStart }
}

struct ExhibitionRatingCount: Equatable, Identifiable {
    let rating: Int
    let count: Int

    var id: Int { rating }
}

enum ExhibitionStatisticsQuery {
    static func descriptor() -> FetchDescriptor<ExhibitionRecord> {
        FetchDescriptor(
            sortBy: [
                SortDescriptor(\ExhibitionRecord.visitDate, order: .reverse),
                SortDescriptor(\ExhibitionRecord.createdAt, order: .reverse),
            ]
        )
    }

    @MainActor
    static func eligibleRecords(
        from records: [ExhibitionRecord]
    ) -> [ExhibitionRecord] {
        records.filter {
            $0.status == .visited
                && $0.ingestionState == .complete
                && $0.visitDate != nil
        }
    }

    @MainActor
    static func annualCounts(
        records: [ExhibitionRecord],
        calendar: Calendar = .autoupdatingCurrent
    ) -> [ExhibitionAnnualCount] {
        var counts: [Int: Int] = [:]
        for record in eligibleRecords(from: records) {
            guard let visitDate = record.visitDate else { continue }
            let year = calendar.component(.year, from: visitDate)
            counts[year, default: 0] += 1
        }

        return counts.keys.sorted(by: >).map {
            ExhibitionAnnualCount(year: $0, count: counts[$0, default: 0])
        }
    }

    @MainActor
    static func topVenues(
        records: [ExhibitionRecord],
        year: Int,
        limit: Int = 5,
        calendar: Calendar = .autoupdatingCurrent
    ) -> [ExhibitionVenueFrequency] {
        guard limit > 0 else { return [] }

        let yearRecords = eligibleRecords(
            in: year,
            from: records,
            calendar: calendar
        )
        var frequencies: [String: (displayName: String, count: Int)] = [:]

        for record in yearRecords {
            guard let venue = record.venue,
                  !venue.normalizedKey.isEmpty else {
                continue
            }
            let existing = frequencies[venue.normalizedKey]
            frequencies[venue.normalizedKey] = (
                displayName: existing?.displayName ?? venue.canonicalName,
                count: (existing?.count ?? 0) + 1
            )
        }

        return frequencies.map {
            ExhibitionVenueFrequency(
                normalizedKey: $0.key,
                displayName: $0.value.displayName,
                count: $0.value.count
            )
        }
        .sorted {
            if $0.count != $1.count {
                return $0.count > $1.count
            }
            if $0.normalizedKey != $1.normalizedKey {
                return $0.normalizedKey < $1.normalizedKey
            }
            return $0.displayName < $1.displayName
        }
        .prefix(limit)
        .map { $0 }
    }

    @MainActor
    static func monthlyRhythm(
        records: [ExhibitionRecord],
        through referenceDate: Date = .now,
        calendar: Calendar = .autoupdatingCurrent
    ) -> [ExhibitionMonthlyCount] {
        guard let referenceMonth = monthStart(
            for: referenceDate,
            calendar: calendar
        ) else {
            return []
        }

        let eligible = eligibleRecords(from: records)
        return (-11...0).compactMap { offset in
            guard let month = calendar.date(
                byAdding: .month,
                value: offset,
                to: referenceMonth
            ) else {
                return nil
            }
            let interval = calendar.dateInterval(of: .month, for: month)
            let count = eligible.reduce(into: 0) { result, record in
                guard let date = record.visitDate,
                      let interval,
                      interval.contains(date) else {
                    return
                }
                result += 1
            }
            return ExhibitionMonthlyCount(
                monthStart: month,
                count: count
            )
        }
    }

    @MainActor
    static func ratingDistribution(
        records: [ExhibitionRecord],
        year: Int,
        calendar: Calendar = .autoupdatingCurrent
    ) -> [ExhibitionRatingCount] {
        let yearRecords = eligibleRecords(
            in: year,
            from: records,
            calendar: calendar
        )
        let counts = Dictionary(
            grouping: yearRecords.compactMap(\.rating)
                .filter { (1...5).contains($0) },
            by: { $0 }
        )
        .mapValues(\.count)

        return (1...5).map {
            ExhibitionRatingCount(
                rating: $0,
                count: counts[$0, default: 0]
            )
        }
    }

    @MainActor
    private static func eligibleRecords(
        in year: Int,
        from records: [ExhibitionRecord],
        calendar: Calendar
    ) -> [ExhibitionRecord] {
        eligibleRecords(from: records).filter {
            guard let visitDate = $0.visitDate else { return false }
            return calendar.component(.year, from: visitDate) == year
        }
    }

    private static func monthStart(
        for date: Date,
        calendar: Calendar
    ) -> Date? {
        calendar.date(
            from: calendar.dateComponents([.year, .month], from: date)
        )
    }
}
