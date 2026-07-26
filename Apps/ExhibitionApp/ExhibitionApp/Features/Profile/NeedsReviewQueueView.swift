import SwiftData
import SwiftUI

private enum NeedsReviewQueueAlert: Identifiable {
    case confirmDeletion(UUID)
    case error(String)

    var id: String {
        switch self {
        case let .confirmDeletion(recordID):
            "delete-\(recordID.uuidString)"
        case let .error(message):
            "error-\(message)"
        }
    }
}

struct NeedsReviewQueueView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var drafts: [ExhibitionRecord]

    private let photoLibrary: any PhotoLibraryServing
    private let textRecognizer: any TextRecognitionServing

    @State private var presentedAlert: NeedsReviewQueueAlert?

    init(
        photoLibrary: any PhotoLibraryServing,
        textRecognizer: any TextRecognitionServing
    ) {
        self.photoLibrary = photoLibrary
        self.textRecognizer = textRecognizer
        _drafts = Query(NeedsReviewQueueQuery.descriptor())
    }

    var body: some View {
        Group {
            if drafts.isEmpty {
                ContentUnavailableView(
                    "沒有待整理草稿",
                    systemImage: "tray",
                    description: Text("回填或手動暫存的草稿會出現在這裡。")
                )
                .accessibilityIdentifier("needs-review-empty-state")
            } else {
                List {
                    ForEach(drafts) { draft in
                        NavigationLink {
                            DraftCompletionView(
                                record: draft,
                                photoLibrary: photoLibrary,
                                textRecognizer: textRecognizer
                            )
                        } label: {
                            NeedsReviewQueueRow(record: draft)
                        }
                        .accessibilityIdentifier(
                            "needs-review-row-\(draft.id.uuidString)"
                        )
                        .swipeActions {
                            Button("刪除", role: .destructive) {
                                presentedAlert = .confirmDeletion(draft.id)
                            }
                            .accessibilityIdentifier(
                                "needs-review-delete-\(draft.id.uuidString)"
                            )
                        }
                    }
                }
                .accessibilityIdentifier("needs-review-list")
            }
        }
        .navigationTitle("待整理")
        .alert(item: $presentedAlert) { alert in
            switch alert {
            case let .confirmDeletion(recordID):
                Alert(
                    title: Text("刪除草稿？"),
                    message: Text("照片引用會一併移除，但系統相簿中的原圖不會刪除。"),
                    primaryButton: .destructive(Text("刪除")) {
                        deleteDraft(recordID)
                    },
                    secondaryButton: .cancel(Text("取消"))
                )
            case let .error(message):
                Alert(
                    title: Text("無法刪除"),
                    message: Text(message),
                    dismissButton: .cancel(Text("好"))
                )
            }
        }
    }

    private func deleteDraft(_ recordID: UUID) {
        guard let record = drafts.first(
            where: { $0.id == recordID }
        ) else {
            return
        }
        do {
            try ExhibitionCreationService(context: modelContext)
                .deleteDraft(record)
        } catch {
            presentedAlert = .error(error.localizedDescription)
        }
    }
}

private struct NeedsReviewQueueRow: View {
    let record: ExhibitionRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(displayTitle)
                .font(.headline)

            Text(displayVenue)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                if let visitDate = record.visitDate {
                    Label {
                        Text(
                            visitDate,
                            format: .dateTime.year().month().day()
                        )
                    } icon: {
                        Image(systemName: "calendar")
                    }
                }

                Label(
                    "\(record.photos.count) 張",
                    systemImage: "photo.on.rectangle"
                )
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            if !missingFields.isEmpty {
                Text("待補：\(missingFields.joined(separator: "、"))")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 4)
    }

    private var displayTitle: String {
        let value = RecordNormalization.displayText(record.title)
        return value.isEmpty ? "未命名展覽" : value
    }

    private var displayVenue: String {
        record.venue?.canonicalName ?? "未填場館"
    }

    private var missingFields: [String] {
        var fields: [String] = []
        if RecordNormalization.key(record.title).isEmpty {
            fields.append("展名")
        }
        if record.venue == nil {
            fields.append("場館")
        }
        if record.status == .visited, record.visitDate == nil {
            fields.append("觀展日期")
        }
        return fields
    }
}

private struct DraftCompletionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let record: ExhibitionRecord

    @State private var draft: ManualExhibitionDraft
    @State private var assistance: ManualEntryAssistance
    @State private var errorMessage: String?

    init(
        record: ExhibitionRecord,
        photoLibrary: any PhotoLibraryServing,
        textRecognizer: any TextRecognitionServing
    ) {
        self.record = record
        _draft = State(initialValue: ManualExhibitionDraft(record: record))
        _assistance = State(
            initialValue: ManualEntryAssistance(
                photoLibrary: photoLibrary,
                textRecognizer: textRecognizer
            )
        )
    }

    var body: some View {
        ManualEntryForm(
            draft: $draft,
            assistance: assistance,
            primaryActionTitle: "完成整理",
            primaryActionAccessibilityIdentifier:
                "needs-review-complete-button"
        ) {
            completeDraft()
        }
        .navigationTitle("整理草稿")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            assistance.recognizeAssets(
                record.photos
                    .sorted { $0.sortOrder < $1.sortOrder }
                    .map(\.localIdentifier)
            )
        }
        .task(id: draft.venueName) {
            await assistance.updateVenueSuggestions(
                for: draft.venueName,
                in: modelContext
            )
        }
        .onDisappear {
            assistance.cancel()
        }
        .alert("無法完成整理", isPresented: errorIsPresented) {
            Button("好", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "請稍後再試。")
        }
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private func completeDraft() {
        do {
            try ExhibitionCreationService(context: modelContext).update(
                record,
                with: draft.creationInput,
                ingestionState: .complete
            )
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
