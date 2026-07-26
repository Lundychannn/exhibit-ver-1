import SwiftData
import SwiftUI

private enum ExhibitionDetailSheet: Identifiable {
    case addPhotos
    case shareCard(URL)

    var id: String {
        switch self {
        case .addPhotos:
            "add-photos"
        case .shareCard:
            "share-card"
        }
    }
}

struct PhotoViewerDestination: Identifiable {
    let initialIdentifier: String

    var id: String { initialIdentifier }
}

struct ExhibitionDetailView: View {
    let recordID: UUID
    let photoLibrary: any PhotoLibraryServing

    @Query private var records: [ExhibitionRecord]

    init(
        recordID: UUID,
        photoLibrary: any PhotoLibraryServing
    ) {
        self.recordID = recordID
        self.photoLibrary = photoLibrary
        let targetID = recordID
        _records = Query(
            filter: #Predicate<ExhibitionRecord> {
                $0.id == targetID
            }
        )
    }

    var body: some View {
        Group {
            if let record = records.first {
                ExhibitionDetailContent(
                    record: record,
                    photoLibrary: photoLibrary
                )
            } else {
                ContentUnavailableView(
                    "找不到展覽",
                    systemImage: "questionmark.folder"
                )
            }
        }
        .navigationTitle(records.first?.title ?? "展覽詳情")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ExhibitionDetailContent: View {
    @Environment(\.modelContext) private var modelContext

    let record: ExhibitionRecord
    let photoLibrary: any PhotoLibraryServing

    @State private var coverSource: ResolvedCoverSource?
    @State private var publicReviewDraft: String
    @State private var privateNoteDraft: String
    @State private var presentedSheet: ExhibitionDetailSheet?
    @State private var viewerDestination: PhotoViewerDestination?
    @State private var pendingRemoval: PhotoReferenceRecord?
    @State private var errorMessage: String?
    @State private var savedMessage: String?
    @State private var isRenderingShareCard = false

    init(
        record: ExhibitionRecord,
        photoLibrary: any PhotoLibraryServing
    ) {
        self.record = record
        self.photoLibrary = photoLibrary
        _publicReviewDraft = State(initialValue: record.publicReview)
        _privateNoteDraft = State(initialValue: record.privateNote)
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                coverSection
                factsSection
                noteEditors
                gallerySection
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    Task { await generateShareCard() }
                } label: {
                    Label(
                        "分享展覽卡",
                        systemImage: "square.and.arrow.up"
                    )
                }
                .disabled(isRenderingShareCard)
                .accessibilityIdentifier("detail-share-card-button")

                Button {
                    presentedSheet = .addPhotos
                } label: {
                    Label("補充照片", systemImage: "photo.badge.plus")
                }
                .accessibilityIdentifier("detail-add-photos-button")
            }
        }
        .sheet(item: $presentedSheet) { sheet in
            switch sheet {
            case .addPhotos:
                PhotoAdditionSheet(
                    exhibition: record,
                    photoLibrary: photoLibrary
                )
            case let .shareCard(fileURL):
                SystemShareSheet(activityItems: [fileURL])
            }
        }
        .fullScreenCover(item: $viewerDestination) { destination in
            PhotoFullScreenViewer(
                exhibition: record,
                initialIdentifier: destination.initialIdentifier,
                photoLibrary: photoLibrary
            )
        }
        .alert(
            "移除照片引用？",
            isPresented: removalIsPresented,
            presenting: pendingRemoval
        ) { reference in
            Button("移除", role: .destructive) {
                remove(reference)
            }
            Button("取消", role: .cancel) {
                pendingRemoval = nil
            }
        } message: { _ in
            Text("只會從這筆展覽移除引用，不會刪除系統相簿中的原圖。")
        }
        .alert("無法完成", isPresented: errorIsPresented) {
            Button("好", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "請稍後再試。")
        }
        .overlay {
            if isRenderingShareCard {
                ProgressView("生成分享卡…")
                    .padding()
                    .background(
                        .regularMaterial,
                        in: .rect(cornerRadius: 12)
                    )
                    .accessibilityIdentifier(
                        "detail-share-card-progress"
                    )
            }
        }
        .task(id: coverResolutionInput) {
            coverSource = await CoverSourceResolver(photoLibrary: photoLibrary)
                .resolve(record: record, in: modelContext)
        }
    }

    private var coverSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("封面")
                .font(.headline)

            ResolvedCoverView(
                source: coverSource ?? fallbackCoverSource,
                photoLibrary: photoLibrary,
                targetSize: CGSize(width: 480, height: 360)
            )
            .frame(maxWidth: .infinity)
            .clipShape(.rect(cornerRadius: 10))
            .accessibilityIdentifier("detail-cover")

            HStack {
                Text((coverSource ?? fallbackCoverSource).displayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if record.coverPhotoIdentifier != nil {
                    Button("清除指定封面") {
                        clearCover()
                    }
                    .font(.caption)
                    .accessibilityIdentifier("detail-clear-cover-button")
                }
            }
        }
        .padding(.top, 8)
    }

    private var factsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(record.title.isEmpty ? "未命名展覽" : record.title)
                .font(.title2.bold())
                .accessibilityIdentifier("detail-title")

            if let venue = record.venue {
                detailRow("場館", value: venue.canonicalName)
            }
            if let exhibitionPeriodSummary {
                detailRow("展期", value: exhibitionPeriodSummary)
            }
            detailRow("觀展日期", value: visitDateSummary)
            detailRow("狀態", value: record.status.displayName)

            Picker("評分", selection: ratingBinding) {
                Text("未評分").tag(0)
                ForEach(1...5, id: \.self) { rating in
                    Text("\(rating) 星").tag(rating)
                }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("detail-rating-picker")
        }
    }

    private var noteEditors: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("文字記錄")
                .font(.headline)

            TextField(
                "公開短評",
                text: $publicReviewDraft,
                axis: .vertical
            )
            .lineLimit(2...5)
            .textFieldStyle(.roundedBorder)
            .accessibilityIdentifier("detail-public-review-field")

            TextField(
                "私密筆記",
                text: $privateNoteDraft,
                axis: .vertical
            )
            .lineLimit(2...6)
            .textFieldStyle(.roundedBorder)
            .accessibilityIdentifier("detail-private-note-field")

            HStack {
                Button("保存文字記錄") {
                    saveNotes()
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("detail-save-notes-button")

                if let savedMessage {
                    Text(savedMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private var gallerySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("照片")
                    .font(.headline)
                Spacer()
                Text("\(orderedPhotos.count) 張")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            if orderedPhotos.isEmpty {
                ContentUnavailableView {
                    Label("尚無照片", systemImage: "photo.on.rectangle")
                } description: {
                    Text("可從右上角補充照片。")
                }
                .frame(maxWidth: .infinity, minHeight: 180)
            } else {
                ExhibitionPhotoGallery(
                    references: orderedPhotos,
                    selectedCoverIdentifier: record.coverPhotoIdentifier,
                    photoLibrary: photoLibrary,
                    onOpen: { reference in
                        viewerDestination = PhotoViewerDestination(
                            initialIdentifier: reference.localIdentifier
                        )
                    },
                    onSetCover: setCover,
                    onClearCover: clearCover,
                    onRemove: { reference in
                        pendingRemoval = reference
                    }
                )
            }
        }
    }

    private var orderedPhotos: [PhotoReferenceRecord] {
        record.photos.sorted {
            if $0.sortOrder == $1.sortOrder {
                return $0.localIdentifier < $1.localIdentifier
            }
            return $0.sortOrder < $1.sortOrder
        }
    }

    private var coverResolutionInput: CoverResolutionInput {
        CoverResolutionInput(record: record)
    }

    private var fallbackCoverSource: ResolvedCoverSource {
        .generated(coverResolutionInput.generatedCover)
    }

    private var ratingBinding: Binding<Int> {
        Binding(
            get: { record.rating ?? 0 },
            set: { newValue in
                do {
                    try ExhibitionDetailService(context: modelContext)
                        .updateRating(
                            newValue == 0 ? nil : newValue,
                            for: record
                        )
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        )
    }

    private var exhibitionPeriodSummary: String? {
        let formatter = Date.FormatStyle.dateTime
            .year()
            .month()
            .day()
        if let startDate = record.startDate,
           let endDate = record.endDate {
            return "\(startDate.formatted(formatter)) – \(endDate.formatted(formatter))"
        }
        if let startDate = record.startDate {
            return "自 \(startDate.formatted(formatter))"
        }
        if let endDate = record.endDate {
            return "至 \(endDate.formatted(formatter))"
        }
        return nil
    }

    private var visitDateSummary: String {
        let formatter = Date.FormatStyle.dateTime
            .year()
            .month()
            .day()
        if let visitDate = record.visitDate {
            return visitDate.formatted(formatter)
        }
        return "未填"
    }

    private var removalIsPresented: Binding<Bool> {
        Binding(
            get: { pendingRemoval != nil },
            set: { if !$0 { pendingRemoval = nil } }
        )
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private func detailRow(_ label: String, value: String) -> some View {
        LabeledContent(label, value: value)
    }

    private func saveNotes() {
        do {
            try ExhibitionDetailService(context: modelContext).updateNotes(
                publicReview: publicReviewDraft,
                privateNote: privateNoteDraft,
                for: record
            )
            publicReviewDraft = record.publicReview
            privateNoteDraft = record.privateNote
            savedMessage = "已保存"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func setCover(_ reference: PhotoReferenceRecord) {
        do {
            try ExhibitionDetailService(context: modelContext)
                .setCover(reference, for: record)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func clearCover() {
        do {
            try ExhibitionDetailService(context: modelContext)
                .setCover(nil, for: record)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func remove(_ reference: PhotoReferenceRecord) {
        do {
            try ExhibitionDetailService(context: modelContext)
                .removePhotoReference(reference, from: record)
            pendingRemoval = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func generateShareCard() async {
        guard !isRenderingShareCard else { return }
        isRenderingShareCard = true
        defer { isRenderingShareCard = false }

        do {
            let service = ExhibitionShareCardRenderingService(
                photoLibrary: photoLibrary
            )
            let output = try await service.render(
                record: record,
                in: modelContext
            )
            try Task.checkCancellation()
            let fileURL = try service.writePNG(
                output,
                recordID: record.id
            )
            presentedSheet = .shareCard(fileURL)
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
