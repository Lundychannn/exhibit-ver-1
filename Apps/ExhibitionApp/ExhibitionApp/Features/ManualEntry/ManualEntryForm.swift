import SwiftUI

struct ManualEntryForm: View {
    @Binding var draft: ManualExhibitionDraft

    let assistance: ManualEntryAssistance
    let primaryActionTitle: String
    let primaryActionAccessibilityIdentifier: String
    let primaryAction: () -> Void

    var body: some View {
        Form {
            if !draft.photos.isEmpty {
                Section("素材") {
                    LabeledContent(
                        "照片引用",
                        value: "\(draft.photos.count) 張"
                    )
                    Text("觀展日期按照片拍攝日期預填，仍可手動修改。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("展覽") {
                TextField("展名", text: $draft.title)
                    .accessibilityIdentifier("manual-title-field")
                if !assistance.ocrCandidates.title.isEmpty {
                    CandidateChipRow(
                        label: "展名辨識候選",
                        candidates: assistance.ocrCandidates.title,
                        accessibilityPrefix: "ocr-title-candidate"
                    ) { candidate in
                        draft.applySuggestion(candidate, to: .title)
                    }
                }
                Picker("狀態", selection: $draft.status) {
                    ForEach(ExhibitionStatus.allCases) { status in
                        Text(status.displayName).tag(status)
                    }
                }
                optionalDateRow(
                    "開始日期",
                    enabled: $draft.hasStartDate,
                    date: $draft.startDate
                )
                optionalDateRow(
                    "結束日期",
                    enabled: $draft.hasEndDate,
                    date: $draft.endDate
                )
                optionalDateRow(
                    "觀展日期",
                    enabled: $draft.hasVisitDate,
                    date: $draft.visitDate
                )
                Picker("評分", selection: $draft.rating) {
                    Text("未評分").tag(0)
                    ForEach(1...5, id: \.self) { rating in
                        Text("\(rating) 星").tag(rating)
                    }
                }
            }

            Section("場館") {
                TextField("場館名稱", text: $draft.venueName)
                    .accessibilityIdentifier("manual-venue-field")
                if !assistance.ocrCandidates.venue.isEmpty {
                    CandidateChipRow(
                        label: "場館辨識候選",
                        candidates: assistance.ocrCandidates.venue,
                        accessibilityPrefix: "ocr-venue-candidate"
                    ) { candidate in
                        draft.applySuggestion(candidate, to: .venue)
                    }
                }
                if !assistance.venueSuggestions.isEmpty {
                    CandidateChipRow(
                        label: "個人場館",
                        candidates: assistance.venueSuggestions.map(
                            \.canonicalName
                        ),
                        accessibilityPrefix: "venue-autocomplete-candidate"
                    ) { canonicalName in
                        guard let suggestion = assistance.venueSuggestions.first(
                            where: { $0.canonicalName == canonicalName }
                        ) else {
                            return
                        }
                        assistance.selectVenue(suggestion)
                        draft.applySuggestion(
                            suggestion.canonicalName,
                            to: .venue
                        )
                    }
                }
                TextField("城市（可空）", text: $draft.venueCity)
                TextField("地址（可空）", text: $draft.venueAddress)
            }

            Section("文字記錄") {
                TextField(
                    "公開短評",
                    text: $draft.publicReview,
                    axis: .vertical
                )
                TextField(
                    "私密筆記",
                    text: $draft.privateNote,
                    axis: .vertical
                )
                TextField("標籤，以逗號分隔", text: $draft.tagsText)
            }

            Section {
                Button(primaryActionTitle, action: primaryAction)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier(
                        primaryActionAccessibilityIdentifier
                    )
            }
        }
    }

    @ViewBuilder
    private func optionalDateRow(
        _ title: String,
        enabled: Binding<Bool>,
        date: Binding<Date>
    ) -> some View {
        Toggle(title, isOn: enabled)
        if enabled.wrappedValue {
            DatePicker(
                title,
                selection: date,
                displayedComponents: .date
            )
            .labelsHidden()
        }
    }
}
