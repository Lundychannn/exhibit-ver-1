import SwiftData
import SwiftUI

struct StatisticsView: View {
    @Query private var records: [ExhibitionRecord]
    @State private var selectedYear: Int?

    init() {
        _records = Query(ExhibitionStatisticsQuery.descriptor())
    }

    var body: some View {
        let annualCounts = ExhibitionStatisticsQuery.annualCounts(
            records: records
        )
        let years = annualCounts.map(\.year)
        let visibleYear = selectedYear.flatMap {
            years.contains($0) ? $0 : nil
        } ?? years.first

        Group {
            if let visibleYear,
               let annualCount = annualCounts.first(
                where: { $0.year == visibleYear }
               ) {
                statisticsList(
                    year: visibleYear,
                    annualCount: annualCount
                )
            } else {
                ContentUnavailableView(
                    "還沒有統計資料",
                    systemImage: "chart.bar",
                    description: Text("完成一筆「看過」的展覽後，統計會顯示在這裡。")
                )
            }
        }
        .navigationTitle("統計")
        .toolbar {
            if let visibleYear {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ForEach(years, id: \.self) { year in
                            Button {
                                selectedYear = year
                            } label: {
                                if year == visibleYear {
                                    Label("\(year) 年", systemImage: "checkmark")
                                } else {
                                    Text("\(year) 年")
                                }
                            }
                        }
                    } label: {
                        Text("\(visibleYear) 年")
                    }
                    .accessibilityIdentifier("statistics-year-menu")
                }
            }
        }
        .task(id: years) {
            guard let selectedYear,
                  years.contains(selectedYear) else {
                self.selectedYear = years.first
                return
            }
        }
    }

    private func statisticsList(
        year: Int,
        annualCount: ExhibitionAnnualCount
    ) -> some View {
        let topVenues = ExhibitionStatisticsQuery.topVenues(
            records: records,
            year: year
        )
        let monthlyRhythm = ExhibitionStatisticsQuery.monthlyRhythm(
            records: records
        )
        let ratingDistribution = ExhibitionStatisticsQuery.ratingDistribution(
            records: records,
            year: year
        )

        return List {
            Section("年度觀展數") {
                LabeledContent("\(year) 年") {
                    Text("\(annualCount.count) 場")
                        .monospacedDigit()
                }
            }

            Section("常去場館 · 前五") {
                if topVenues.isEmpty {
                    Text("這一年沒有場館資料")
                        .foregroundStyle(.secondary)
                } else {
                    let maximum = topVenues.map(\.count).max() ?? 1
                    ForEach(topVenues) { venue in
                        StatisticBarRow(
                            label: venue.displayName,
                            value: venue.count,
                            maximum: maximum,
                            valueLabel: "\(venue.count) 次"
                        )
                    }
                }
            }

            Section("月度節奏 · 近十二個月") {
                let maximum = monthlyRhythm.map(\.count).max() ?? 1
                ForEach(monthlyRhythm) { month in
                    StatisticBarRow(
                        label: month.monthStart.formatted(
                            .dateTime.year().month(.abbreviated)
                        ),
                        value: month.count,
                        maximum: max(maximum, 1),
                        valueLabel: "\(month.count)"
                    )
                }
            }

            Section("評分分佈") {
                let maximum = ratingDistribution.map(\.count).max() ?? 1
                ForEach(ratingDistribution.reversed()) { rating in
                    StatisticBarRow(
                        label: String(repeating: "★", count: rating.rating),
                        value: rating.count,
                        maximum: max(maximum, 1),
                        valueLabel: "\(rating.count)"
                    )
                }
            }
        }
        .accessibilityIdentifier("statistics-list")
    }
}

private struct StatisticBarRow: View {
    let label: String
    let value: Int
    let maximum: Int
    let valueLabel: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                Spacer()
                Text(valueLabel)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            ProgressView(
                value: Double(value),
                total: Double(max(maximum, 1))
            )
        }
    }
}
