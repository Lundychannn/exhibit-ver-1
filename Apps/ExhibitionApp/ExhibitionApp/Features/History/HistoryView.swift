import SwiftData
import SwiftUI

struct HistoryView: View {
    @Query(sort: \ExhibitionRecord.createdAt, order: .reverse)
    private var exhibitions: [ExhibitionRecord]

    var body: some View {
        Group {
            if exhibitions.isEmpty {
                ContentUnavailableView(
                    "展歷尚未建立",
                    systemImage: "photo.on.rectangle.angled",
                    description: Text("點選下方「記錄」開始建立第一個展覽。")
                )
                .accessibilityIdentifier("history-empty-state")
            } else {
                List(exhibitions) { exhibition in
                    ExhibitionHistoryRow(exhibition: exhibition)
                }
            }
        }
        .navigationTitle("展歷")
    }
}

private struct ExhibitionHistoryRow: View {
    let exhibition: ExhibitionRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(exhibition.title.isEmpty ? "未命名展覽" : exhibition.title)
                .font(.headline)
            if let venue = exhibition.venue {
                Text(venue.canonicalName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if let visitDate = exhibition.visitDate {
                Text(visitDate, format: .dateTime.year().month().day())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityIdentifier("history-record-\(exhibition.id.uuidString)")
    }
}
