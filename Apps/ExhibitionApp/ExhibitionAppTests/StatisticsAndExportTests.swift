import SwiftData
import XCTest
@testable import ExhibitionApp

@MainActor
final class StatisticsAndExportTests: XCTestCase {
    func testStatisticsPopulationExcludesWantToSeeAndNeedsReviewAcrossYears() {
        let records = [
            record(title: "2025 Complete", visitDate: date(2025, 12, 31)),
            record(title: "2026 Complete", visitDate: date(2026, 1, 1)),
            record(
                title: "Want",
                status: .wantToSee,
                visitDate: nil
            ),
            record(
                title: "Draft",
                visitDate: date(2026, 2, 1),
                ingestionState: .needsReview
            ),
        ]

        let counts = ExhibitionStatisticsQuery.annualCounts(
            records: records,
            calendar: calendar
        )

        XCTAssertEqual(
            counts,
            [
                ExhibitionAnnualCount(year: 2026, count: 1),
                ExhibitionAnnualCount(year: 2025, count: 1),
            ]
        )
        XCTAssertTrue(
            ExhibitionStatisticsQuery.annualCounts(
                records: [
                    record(
                        title: "Only Want",
                        status: .wantToSee,
                        visitDate: nil
                    ),
                    record(
                        title: "Only Draft",
                        ingestionState: .needsReview
                    ),
                ],
                calendar: calendar
            ).isEmpty
        )
    }

    func testTopFiveVenuesUseCountsAndDeterministicTieOrder() {
        let alpha = venue("Alpha")
        let beta = venue("Beta")
        let gamma = venue("Gamma")
        let delta = venue("Delta")
        let epsilon = venue("Epsilon")
        let zeta = venue("Zeta")
        let records = [
            record(title: "Gamma 1", venue: gamma),
            record(title: "Gamma 2", venue: gamma),
            record(title: "Zeta", venue: zeta),
            record(title: "Beta", venue: beta),
            record(title: "Alpha", venue: alpha),
            record(title: "Epsilon", venue: epsilon),
            record(title: "Delta", venue: delta),
        ]

        let frequencies = ExhibitionStatisticsQuery.topVenues(
            records: records,
            year: 2026,
            calendar: calendar
        )

        XCTAssertEqual(
            frequencies.map(\.displayName),
            ["Gamma", "Alpha", "Beta", "Delta", "Epsilon"]
        )
        XCTAssertEqual(frequencies.map(\.count), [2, 1, 1, 1, 1])
    }

    func testMonthlyRhythmReturnsTwelveMonthsAcrossYearBoundary() {
        let records = [
            record(title: "March", visitDate: date(2025, 3, 1)),
            record(title: "December", visitDate: date(2025, 12, 31)),
            record(title: "January", visitDate: date(2026, 1, 1)),
            record(title: "February", visitDate: date(2026, 2, 28)),
            record(title: "Too Old", visitDate: date(2025, 2, 28)),
            record(
                title: "Draft",
                visitDate: date(2026, 2, 1),
                ingestionState: .needsReview
            ),
        ]

        let rhythm = ExhibitionStatisticsQuery.monthlyRhythm(
            records: records,
            through: date(2026, 2, 15),
            calendar: calendar
        )

        XCTAssertEqual(rhythm.count, 12)
        XCTAssertEqual(
            rhythm.map { calendar.component(.month, from: $0.monthStart) },
            [3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 1, 2]
        )
        XCTAssertEqual(rhythm.map(\.count), [1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1])
    }

    func testRatingDistributionEmitsEveryStarAndUsesSelectedYear() {
        let records = [
            record(title: "One", rating: 1),
            record(title: "Five A", rating: 5),
            record(title: "Five B", rating: 5),
            record(title: "Nil", rating: nil),
            record(
                title: "Other Year",
                visitDate: date(2025, 1, 1),
                rating: 3
            ),
            record(
                title: "Draft",
                rating: 4,
                ingestionState: .needsReview
            ),
        ]

        let distribution = ExhibitionStatisticsQuery.ratingDistribution(
            records: records,
            year: 2026,
            calendar: calendar
        )

        XCTAssertEqual(distribution.map(\.rating), [1, 2, 3, 4, 5])
        XCTAssertEqual(distribution.map(\.count), [1, 0, 0, 0, 2])
    }

    func testJSONRoundTripContainsCompleteRelationalSnapshotAndAllStatuses() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let complete = try ExhibitionCreationService(
            context: context,
            seedGenerator: { 314 }
        ).save(
            ExhibitionCreationInput(
                title: "完整展覽",
                startDate: date(2026, 1, 1),
                endDate: date(2026, 3, 31),
                visitDate: date(2026, 2, 2),
                status: .visited,
                rating: 5,
                publicReview: "公開短評",
                privateNote: "私密\n筆記",
                coverPhotoIdentifier: "asset-2",
                venueName: "City Museum",
                venueAddress: "1 Museum Road",
                venueCity: "Shanghai",
                tagNames: ["光影"],
                photos: [
                    PhotoReferenceInput(
                        localIdentifier: "asset-2",
                        capturedAt: date(2026, 2, 2),
                        sortOrder: 1,
                        lastAvailability: .available
                    ),
                    PhotoReferenceInput(
                        localIdentifier: "asset-1",
                        capturedAt: date(2026, 2, 2),
                        sortOrder: 0,
                        lastAvailability: .available
                    ),
                ]
            ),
            ingestionState: .complete
        )
        complete.photos.first(where: { $0.localIdentifier == "asset-1" })?
            .artworkNote = "作品一"

        var wantInput = ExhibitionCreationInput(
            title: "想看的展",
            status: .wantToSee,
            venueName: "Future Gallery"
        )
        wantInput.visitDate = nil
        _ = try ExhibitionCreationService(context: context).save(
            wantInput,
            ingestionState: .complete
        )
        _ = try ExhibitionCreationService(context: context).save(
            ExhibitionCreationInput(),
            ingestionState: .needsReview
        )
        context.insert(
            YearWallState(year: 2026, roomOrdinal: 0, wallSeed: 8_181)
        )
        try context.save()

        let exportedAt = date(2026, 7, 26)
        let data = try ExhibitionExportService(context: context).jsonData(
            exportedAt: exportedAt
        )
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let archive = try decoder.decode(
            ExhibitionExportArchive.self,
            from: data
        )

        XCTAssertEqual(archive.formatVersion, 1)
        XCTAssertEqual(archive.exportedAt, exportedAt)
        XCTAssertEqual(archive.exhibitions.count, 3)
        XCTAssertEqual(
            Set(archive.exhibitions.map(\.status)),
            Set([.visited, .wantToSee])
        )
        XCTAssertEqual(
            Set(archive.exhibitions.map(\.ingestionState)),
            Set([.complete, .needsReview])
        )
        let exportedComplete = try XCTUnwrap(
            archive.exhibitions.first(where: { $0.id == complete.id })
        )
        XCTAssertEqual(exportedComplete.generatedCover?.title, "完整展覽")
        XCTAssertEqual(exportedComplete.generatedCover?.seed, 314)
        XCTAssertEqual(exportedComplete.generatedCover?.paletteVersion, "v2")
        XCTAssertEqual(exportedComplete.photoLocalIdentifiers, ["asset-1", "asset-2"])
        XCTAssertEqual(archive.venues.count, 2)
        XCTAssertEqual(archive.tags.map(\.normalizedKey), ["光影"])
        XCTAssertEqual(archive.photoReferences.count, 2)
        XCTAssertEqual(
            archive.photoReferences.first(
                where: { $0.localIdentifier == "asset-1" }
            )?.artworkNote,
            "作品一"
        )
        XCTAssertEqual(
            archive.yearWallStates,
            [
                YearWallStateExportRecord(
                    year: 2026,
                    roomOrdinal: 0,
                    wallSeed: 8_181
                ),
            ]
        )

        let statisticalCounts = ExhibitionStatisticsQuery.annualCounts(
            records: try context.fetch(FetchDescriptor<ExhibitionRecord>()),
            calendar: calendar
        )
        XCTAssertEqual(statisticalCounts, [
            ExhibitionAnnualCount(year: 2026, count: 1),
        ])
    }

    func testCSVQuotesCommasQuotesAndNewlinesWithoutCreatingExtraLogicalRows() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let publicReview = "她說, \"很好\"\n第二行"
        let privateNote = "內部\r\n備註, \"保留\""
        var input = ExhibitionCreationInput(
            title: "逗號, 展",
            visitDate: date(2026, 4, 5),
            status: .visited,
            publicReview: publicReview,
            privateNote: privateNote,
            venueName: "Museum, East"
        )
        input.photos = [
            PhotoReferenceInput(
                localIdentifier: "csv-photo",
                capturedAt: date(2026, 4, 5),
                sortOrder: 0,
                lastAvailability: .available
            ),
        ]
        _ = try ExhibitionCreationService(context: context).save(
            input,
            ingestionState: .complete
        )

        let csv = try ExhibitionExportService(context: context).csvString()
        let rows = parseCSV(csv)

        XCTAssertEqual(rows.count, 2)
        guard rows.count == 2 else { return }
        XCTAssertEqual(rows[0].count, 12)
        XCTAssertEqual(rows[1].count, 12)
        guard rows[1].count == 12 else { return }
        XCTAssertEqual(rows[1][1], "逗號, 展")
        XCTAssertEqual(rows[1][2], "Museum, East")
        XCTAssertEqual(rows[1][9], publicReview)
        XCTAssertEqual(rows[1][10], privateNote)
        XCTAssertEqual(rows[1][11], "1")
        XCTAssertTrue(csv.contains("\"她說, \"\"很好\"\"\n第二行\""))
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(
            from: DateComponents(
                year: year,
                month: month,
                day: day,
                hour: 12
            )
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
        rating: Int? = nil,
        ingestionState: IngestionState = .complete,
        venue: VenueRecord? = nil
    ) -> ExhibitionRecord {
        ExhibitionRecord(
            title: title,
            visitDate: visitDate ?? (
                status == .visited ? date(2026, 7, 1) : nil
            ),
            status: status,
            rating: rating,
            createdAt: date(2026, 7, 1),
            updatedAt: date(2026, 7, 1),
            ingestionState: ingestionState,
            venue: venue
        )
    }

    private func parseCSV(_ csv: String) -> [[String]] {
        let characters = Array(csv)
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var isInsideQuotes = false
        var index = 0

        while index < characters.count {
            let character = characters[index]
            if character == "\"" {
                if isInsideQuotes,
                   index + 1 < characters.count,
                   characters[index + 1] == "\"" {
                    field.append("\"")
                    index += 1
                } else {
                    isInsideQuotes.toggle()
                }
            } else if character == ",", !isInsideQuotes {
                row.append(field)
                field = ""
            } else if (character == "\r" || character == "\r\n"),
                      !isInsideQuotes {
                if index + 1 < characters.count,
                   characters[index + 1] == "\n" {
                    index += 1
                }
                row.append(field)
                rows.append(row)
                field = ""
                row = []
            } else if character == "\n", !isInsideQuotes {
                row.append(field)
                rows.append(row)
                field = ""
                row = []
            } else {
                field.append(character)
            }
            index += 1
        }

        if !field.isEmpty || !row.isEmpty {
            row.append(field)
            rows.append(row)
        }
        return rows
    }
}
