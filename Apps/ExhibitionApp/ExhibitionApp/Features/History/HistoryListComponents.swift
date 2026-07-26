import SwiftUI

struct HistoryGroupedList: View {
    let groups: [ExhibitionHistoryGroup]
    let years: [Int]
    let firstGroupID: (Int) -> ExhibitionHistoryGroupID?
    let photoLibrary: any PhotoLibraryServing

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                    ForEach(groups) { group in
                        Section {
                            ForEach(group.records) { exhibition in
                                NavigationLink(
                                    value: HistoryRoute.exhibitionDetail(
                                        exhibition.id
                                    )
                                ) {
                                    ExhibitionHistoryRow(
                                        exhibition: exhibition,
                                        photoLibrary: photoLibrary
                                    )
                                }
                                .buttonStyle(.plain)
                                Divider()
                                    .padding(.leading, 100)
                            }
                        } header: {
                            HistoryGroupHeader(group: group)
                                .id(group.id)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.trailing, years.isEmpty ? 0 : 38)
                .padding(.bottom, 24)
            }
            .overlay(alignment: .trailing) {
                if !years.isEmpty {
                    HistoryYearScrubber(years: years) { year in
                        guard let target = firstGroupID(year) else { return }
                        withAnimation {
                            proxy.scrollTo(target, anchor: .top)
                        }
                    }
                    .padding(.trailing, 6)
                }
            }
        }
    }
}

private struct HistoryGroupHeader: View {
    let group: ExhibitionHistoryGroup

    var body: some View {
        HStack {
            Text(title)
                .font(.headline)
            Spacer()
            Text("\(group.records.count)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 10)
        .background(.background)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(groupAccessibilityIdentifier)
    }

    private var title: String {
        switch group.id {
        case .wantToSee:
            "想看"
        case let .month(year, month):
            date(year: year, month: month)
                .formatted(.dateTime.year().month(.wide))
        case let .year(year):
            "\(year)年"
        }
    }

    private var groupAccessibilityIdentifier: String {
        switch group.id {
        case .wantToSee:
            "history-group-want-to-see"
        case let .month(year, month):
            "history-group-month-\(year)-\(month)"
        case let .year(year):
            "history-group-year-\(year)"
        }
    }

    private func date(year: Int, month: Int) -> Date {
        Calendar.autoupdatingCurrent.date(
            from: DateComponents(year: year, month: month)
        ) ?? .distantPast
    }
}

private struct HistoryYearScrubber: View {
    let years: [Int]
    let onSelect: (Int) -> Void

    var body: some View {
        VStack(spacing: 2) {
            ForEach(years, id: \.self) { year in
                Button {
                    onSelect(year)
                } label: {
                    Text(String(year).suffix(2))
                        .font(.caption2.monospacedDigit())
                        .frame(minWidth: 26, minHeight: 24)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("跳到 \(year) 年")
                .accessibilityIdentifier("history-year-scrubber-\(year)")
            }
        }
        .padding(.vertical, 6)
        .background(.background.opacity(0.92))
    }
}

private struct ExhibitionHistoryRow: View {
    let exhibition: ExhibitionRecord
    let photoLibrary: any PhotoLibraryServing

    var body: some View {
        HStack(spacing: 12) {
            ExhibitionCoverThumbnail(
                exhibition: exhibition,
                photoLibrary: photoLibrary
            )
            .clipShape(.rect(cornerRadius: 6))

            VStack(alignment: .leading, spacing: 5) {
                Text(exhibition.title.isEmpty ? "未命名展覽" : exhibition.title)
                    .font(.headline)
                    .lineLimit(2)

                if let venue = exhibition.venue {
                    Text(venue.canonicalName)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                if let visitDate = exhibition.visitDate {
                    Text(visitDate, format: .dateTime.year().month().day())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text(exhibition.status.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)

            if let rating = exhibition.rating {
                Text("\(rating)★")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("history-record-\(exhibition.id.uuidString)")
    }
}
