import SwiftData
import XCTest
@testable import ExhibitionApp

@MainActor
final class ExhibitionHistoryQueryTests: XCTestCase {
    func testGroupingUsesTwelveCalendarMonthsAndKeepsWantToSeeFirst() {
        let referenceDate = date(2026, 7, 26)
        let wantToSee = record(
            title: "Want",
            status: .wantToSee,
            visitDate: nil
        )
        let currentMonth = record(title: "July", visitDate: date(2026, 7, 1))
        let crossYearMonth = record(title: "January", visitDate: date(2026, 1, 2))
        let exactBoundary = record(title: "Boundary", visitDate: date(2025, 8, 1))
        let oneDayOlder = record(title: "Older", visitDate: date(2025, 7, 31))

        let result = ExhibitionHistoryQuery.result(
            records: [
                oneDayOlder,
                exactBoundary,
                crossYearMonth,
                currentMonth,
                wantToSee,
            ],
            referenceDate: referenceDate,
            calendar: calendar
        )

        XCTAssertEqual(
            result.groups.map(\.id),
            [
                .wantToSee,
                .month(year: 2026, month: 7),
                .month(year: 2026, month: 1),
                .month(year: 2025, month: 8),
                .year(2025),
            ]
        )
        XCTAssertEqual(result.groups.first?.records.map(\.title), ["Want"])
    }

    func testGroupingCountsCrossYearRecordsAndUndatedDraftsWithoutDroppingThem() {
        let undatedDraft = record(
            title: "Needs Date",
            status: .visited,
            visitDate: nil,
            usesDefaultVisitDate: false
        )
        let records = [
            undatedDraft,
            record(title: "December A", visitDate: date(2025, 12, 5)),
            record(title: "December B", visitDate: date(2025, 12, 20)),
            record(title: "Old 2024", visitDate: date(2024, 3, 8)),
        ]

        let result = ExhibitionHistoryQuery.result(
            records: records,
            referenceDate: date(2026, 7, 26),
            calendar: calendar
        )

        XCTAssertEqual(result.groups.map(\.records.count), [1, 2, 1])
        XCTAssertEqual(result.groups.map(\.id), [
            .wantToSee,
            .month(year: 2025, month: 12),
            .year(2024),
        ])
    }

    func testStatusVenueAndRatingFiltersStack() {
        let alpha = venue("Alpha Gallery")
        let beta = venue("Beta Museum")
        let records = [
            record(
                title: "Match",
                rating: 5,
                venue: alpha
            ),
            record(
                title: "Wrong Rating",
                rating: 3,
                venue: alpha
            ),
            record(
                title: "Wrong Venue",
                rating: 5,
                venue: beta
            ),
            record(
                title: "Wrong Status",
                status: .wantToSee,
                visitDate: nil,
                rating: 5,
                venue: alpha
            ),
        ]
        let filter = ExhibitionHistoryFilter(
            statuses: [.visited],
            venueKeys: [alpha.normalizedKey],
            ratings: [5]
        )

        let result = ExhibitionHistoryQuery.result(
            records: records,
            filter: filter,
            calendar: calendar
        )

        XCTAssertEqual(result.orderedRecords.map(\.title), ["Match"])
    }

    func testSearchMatchesNormalizedTitleCanonicalVenueAndAlias() {
        let venue = VenueRecord(
            canonicalName: "Musée Lumière",
            normalizedKey: RecordNormalization.key("Musée Lumière"),
            aliases: ["Light House"]
        )
        let records = [
            record(title: "ＡＲＴ   NOW", venue: venue),
            record(title: "Elsewhere", venue: venue),
        ]

        let titleMatch = ExhibitionHistoryQuery.result(
            records: records,
            searchText: "art now",
            calendar: calendar
        )
        let venueMatch = ExhibitionHistoryQuery.result(
            records: records,
            searchText: "musee",
            calendar: calendar
        )
        let aliasMatch = ExhibitionHistoryQuery.result(
            records: records,
            searchText: "light house",
            calendar: calendar
        )

        XCTAssertEqual(titleMatch.orderedRecords.map(\.title), ["ＡＲＴ NOW"])
        XCTAssertEqual(venueMatch.orderedRecords.count, 2)
        XCTAssertEqual(aliasMatch.orderedRecords.count, 2)
    }

    func testOrderedRecordsForYearAreChronologicalAndVisitedOnly() {
        let records = [
            record(title: "Latest", visitDate: date(2024, 12, 2)),
            record(title: "Earliest", visitDate: date(2024, 1, 3)),
            record(title: "Other Year", visitDate: date(2023, 8, 4)),
            record(
                title: "Want",
                status: .wantToSee,
                visitDate: date(2024, 6, 1)
            ),
        ]

        let ordered = ExhibitionHistoryQuery.orderedRecords(
            forYear: 2024,
            from: records,
            calendar: calendar
        )

        XCTAssertEqual(ordered.map(\.title), ["Earliest", "Latest"])
    }

    func testDescriptorReturnsNewestCreatedRecordFirst() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let earlier = record(
            title: "Earlier",
            visitDate: date(2024, 1, 1),
            createdAt: date(2024, 1, 1)
        )
        let later = record(
            title: "Later",
            visitDate: date(2024, 2, 1),
            createdAt: date(2024, 2, 1)
        )
        context.insert(earlier)
        context.insert(later)
        try context.save()

        let fetched = try context.fetch(ExhibitionHistoryQuery.descriptor())

        XCTAssertEqual(fetched.map(\.title), ["Later", "Earlier"])
    }

    func testVenueOptionsDeduplicateAndSortByUsageInResultSet() {
        let alpha = venue("Alpha")
        let beta = venue("Beta")
        let records = [
            record(title: "A1", venue: alpha),
            record(title: "B1", venue: beta),
            record(title: "B2", venue: beta),
        ]

        let options = ExhibitionHistoryQuery.venueOptions(from: records)

        XCTAssertEqual(options.map(\.displayName), ["Beta", "Alpha"])
        XCTAssertEqual(options.map(\.recordCount), [2, 1])
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(
            from: DateComponents(year: year, month: month, day: day)
        )!
    }

    private func venue(_ name: String) -> VenueRecord {
        VenueRecord(
            canonicalName: name,
            normalizedKey: RecordNormalization.key(name)
        )
    }

    private func record(
        title: String,
        status: ExhibitionStatus = .visited,
        visitDate: Date? = nil,
        usesDefaultVisitDate: Bool = true,
        rating: Int? = nil,
        venue: VenueRecord? = nil,
        createdAt: Date? = nil
    ) -> ExhibitionRecord {
        ExhibitionRecord(
            title: RecordNormalization.displayText(title),
            visitDate: visitDate ?? (
                usesDefaultVisitDate && status == .visited
                    ? date(2026, 7, 1)
                    : nil
            ),
            status: status,
            rating: rating,
            createdAt: createdAt ?? date(2026, 7, 1),
            updatedAt: createdAt ?? date(2026, 7, 1),
            ingestionState: .complete,
            venue: venue
        )
    }
}
