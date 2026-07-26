import SwiftUI

struct HistoryFilterSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var filter: ExhibitionHistoryFilter
    let venues: [ExhibitionVenueFilterOption]

    var body: some View {
        NavigationStack {
            Form {
                Section("狀態") {
                    ForEach(ExhibitionStatus.allCases) { status in
                        Toggle(
                            status.displayName,
                            isOn: statusBinding(status)
                        )
                        .accessibilityIdentifier(
                            "history-filter-status-\(status.rawValue)"
                        )
                    }
                }

                Section("場館") {
                    if venues.isEmpty {
                        Text("尚無場館")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(venues) { venue in
                            Toggle(
                                isOn: venueBinding(venue.normalizedKey)
                            ) {
                                LabeledContent(
                                    venue.displayName,
                                    value: "\(venue.recordCount)"
                                )
                            }
                            .accessibilityIdentifier(
                                "history-filter-venue-\(venue.normalizedKey)"
                            )
                        }
                    }
                }

                Section("評分") {
                    ForEach(1...5, id: \.self) { rating in
                        Toggle(
                            "\(rating) 星",
                            isOn: ratingBinding(rating)
                        )
                        .accessibilityIdentifier(
                            "history-filter-rating-\(rating)"
                        )
                    }
                }
            }
            .navigationTitle("篩選")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("清除") {
                        filter.clear()
                    }
                    .disabled(!filter.isActive)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                    .accessibilityIdentifier("history-filter-done-button")
                }
            }
        }
    }

    private func statusBinding(_ status: ExhibitionStatus) -> Binding<Bool> {
        Binding(
            get: { filter.statuses.contains(status) },
            set: { isSelected in
                if isSelected {
                    filter.statuses.insert(status)
                } else {
                    filter.statuses.remove(status)
                }
            }
        )
    }

    private func venueBinding(_ normalizedKey: String) -> Binding<Bool> {
        Binding(
            get: { filter.venueKeys.contains(normalizedKey) },
            set: { isSelected in
                if isSelected {
                    filter.venueKeys.insert(normalizedKey)
                } else {
                    filter.venueKeys.remove(normalizedKey)
                }
            }
        )
    }

    private func ratingBinding(_ rating: Int) -> Binding<Bool> {
        Binding(
            get: { filter.ratings.contains(rating) },
            set: { isSelected in
                if isSelected {
                    filter.ratings.insert(rating)
                } else {
                    filter.ratings.remove(rating)
                }
            }
        )
    }
}
