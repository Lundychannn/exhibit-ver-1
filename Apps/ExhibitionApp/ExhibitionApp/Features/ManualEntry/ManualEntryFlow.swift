import ExhibitionPosterAppIntegration
import ExhibitionPosterLayout
import Photos
import PhotosUI
import SwiftData
import SwiftUI
import UIKit

enum ManualEntryStep: Int, CaseIterable, Hashable {
    case sourceStart
    case manualForm
    case confirmation
}

private struct VenueLookupKey: Hashable {
    let step: ManualEntryStep
    let query: String
}

struct ManualEntryFlow: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    private let photoLibrary: any PhotoLibraryServing
    private let imagePasteboard: any ImagePasteboardServing

    @State private var assistance: ManualEntryAssistance
    @State private var step: ManualEntryStep = .sourceStart
    @State private var draft = ManualExhibitionDraft()
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var pendingLimitedIdentifiers: [String] = []
    @State private var isProcessingMaterial = false
    @State private var showsCamera = false
    @State private var showsLimitedAccessPrompt = false
    @State private var hasPasteboardImage = false
    @State private var resolvedCoverSource: ResolvedCoverSource?
    @State private var errorMessage: String?

    init(
        photoLibrary: any PhotoLibraryServing = PhotoKitLibraryService(),
        textRecognizer: any TextRecognitionServing = VisionTextRecognitionService(),
        imagePasteboard: any ImagePasteboardServing = SystemImagePasteboardService()
    ) {
        self.photoLibrary = photoLibrary
        self.imagePasteboard = imagePasteboard
        _assistance = State(
            initialValue: ManualEntryAssistance(
                photoLibrary: photoLibrary,
                textRecognizer: textRecognizer
            )
        )
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(navigationTitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("取消") { dismiss() }
                    }
                    if step == .manualForm {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("先存草稿") { save(as: .needsReview) }
                                .accessibilityIdentifier("manual-save-draft-button")
                        }
                    }
                }
                .disabled(isProcessingMaterial)
                .overlay {
                    if isProcessingMaterial {
                        ProgressView("處理照片中…")
                            .padding()
                    }
                }
        }
        .onChange(of: pickerItems) { _, newItems in
            guard !newItems.isEmpty else { return }
            Task { await receivePickerItems(newItems) }
        }
        .task {
            hasPasteboardImage = PasteboardCoverCoordinator(
                pasteboard: imagePasteboard,
                photoLibrary: photoLibrary
            ).detectImageWithoutReading()
        }
        .task(id: venueLookupKey) {
            guard step == .manualForm else {
                assistance.clearVenueSuggestions()
                return
            }
            await assistance.updateVenueSuggestions(
                for: draft.venueName,
                in: modelContext
            )
        }
        .onDisappear {
            assistance.cancel()
        }
        .sheet(isPresented: $showsCamera) {
            CameraCaptureView(
                onCapture: { image in
                    showsCamera = false
                    Task { await receiveCapturedImage(image) }
                },
                onCancel: { showsCamera = false }
            )
            .ignoresSafeArea()
        }
        .alert("需要調整有限照片權限", isPresented: $showsLimitedAccessPrompt) {
            Button("管理可存取照片") {
                Task { await expandLimitedLibraryAndRetry() }
            }
            Button("取消", role: .cancel) {
                pendingLimitedIdentifiers = []
            }
        } message: {
            Text("請把剛選取的照片加入此 App 的可存取集合；確認可讀後才會保存引用。")
        }
        .alert("無法繼續", isPresented: errorIsPresented) {
            Button("好", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "請稍後再試。")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .sourceStart:
            sourceStart
        case .manualForm:
            manualForm
        case .confirmation:
            confirmation
        }
    }

    private var sourceStart: some View {
        ContentUnavailableView {
            Label("新增展覽", systemImage: "plus.rectangle.on.folder")
        } description: {
            Text("先選擇素材來源；照片原圖由系統相簿管理，純手動路徑不需要照片權限。")
        } actions: {
            VStack(spacing: 12) {
                Button {
                    beginCameraCapture()
                } label: {
                    Label("拍照", systemImage: "camera")
                }
                .buttonStyle(.borderedProminent)
                .disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))
                .accessibilityIdentifier("manual-flow-camera-button")

                PhotosPicker(
                    selection: $pickerItems,
                    maxSelectionCount: nil,
                    selectionBehavior: .ordered,
                    matching: .images,
                    preferredItemEncoding: .current,
                    photoLibrary: .shared()
                ) {
                    Label("從相簿選取", systemImage: "photo.on.rectangle")
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("manual-flow-library-button")

                if hasPasteboardImage {
                    Button {
                        Task { await pasteImageAsSpecifiedCover() }
                    } label: {
                        Label("貼上作封面", systemImage: "doc.on.clipboard")
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("manual-flow-paste-cover-button")
                }

                Button("純手動") {
                    step = .manualForm
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("manual-flow-start-button")
            }
        }
    }

    private var manualForm: some View {
        Form {
            if !draft.photos.isEmpty {
                Section("素材") {
                    LabeledContent("照片引用", value: "\(draft.photos.count) 張")
                    Text("觀展日期已按照片拍攝日期的眾數日預填，仍可手動修改。")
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
                optionalDateRow("開始日期", enabled: $draft.hasStartDate, date: $draft.startDate)
                optionalDateRow("結束日期", enabled: $draft.hasEndDate, date: $draft.endDate)
                optionalDateRow("觀展日期", enabled: $draft.hasVisitDate, date: $draft.visitDate)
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
                        candidates: assistance.venueSuggestions.map(\.canonicalName),
                        accessibilityPrefix: "venue-autocomplete-candidate"
                    ) { canonicalName in
                        guard let suggestion = assistance.venueSuggestions.first(
                            where: { $0.canonicalName == canonicalName }
                        ) else { return }
                        assistance.selectVenue(suggestion)
                        draft.applySuggestion(suggestion.canonicalName, to: .venue)
                    }
                }
                TextField("城市（可空）", text: $draft.venueCity)
                TextField("地址（可空）", text: $draft.venueAddress)
            }

            Section("文字記錄") {
                TextField("公開短評", text: $draft.publicReview, axis: .vertical)
                TextField("私密筆記", text: $draft.privateNote, axis: .vertical)
                TextField("標籤，以逗號分隔", text: $draft.tagsText)
            }

            Section {
                Button("下一步：確認") {
                    step = .confirmation
                }
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("manual-review-button")
            }
        }
    }

    private var confirmation: some View {
        Form {
            Section("封面預覽") {
                ResolvedCoverView(
                    source: resolvedCoverSource ?? fallbackCoverSource,
                    photoLibrary: photoLibrary
                )
                .accessibilityHidden(true)

                LabeledContent(
                    "來源",
                    value: (resolvedCoverSource ?? fallbackCoverSource).displayName
                )

                if (resolvedCoverSource ?? fallbackCoverSource).isGenerated {
                    Button("換一張") {
                        draft.rerollGeneratedCover()
                        resolvedCoverSource = fallbackCoverSource
                    }
                    .accessibilityIdentifier("manual-reroll-cover-button")

                    Text("seed \(draft.generatedCoverSeed) · \(PosterPaletteVersion.current.rawValue)")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("generated-cover-parameters")
                }
            }
            Section("確認資料") {
                LabeledContent("展名", value: previewTitle)
                LabeledContent("場館", value: RecordNormalization.displayText(draft.venueName))
                LabeledContent("狀態", value: draft.status.displayName)
                if !draft.photos.isEmpty {
                    LabeledContent("照片引用", value: "\(draft.photos.count) 張")
                }
                if draft.hasVisitDate {
                    LabeledContent("觀展日期") {
                        Text(draft.visitDate, format: .dateTime.year().month().day())
                    }
                }
            }
            Section {
                Button("確認保存") { save(as: .complete) }
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("manual-confirm-save-button")
                Button("返回修改") { step = .manualForm }
                    .frame(maxWidth: .infinity)
            }
        }
        .task(id: draft.coverResolutionInput) {
            await resolveCoverPreview()
        }
    }

    private var navigationTitle: String {
        switch step {
        case .sourceStart: "選擇素材"
        case .manualForm: "手動建檔"
        case .confirmation: "確認保存"
        }
    }

    private var previewTitle: String {
        let normalized = RecordNormalization.displayText(draft.title)
        return normalized.isEmpty ? "未命名展覽" : normalized
    }

    private var fallbackCoverSource: ResolvedCoverSource {
        .generated(draft.coverResolutionInput.generatedCover)
    }

    private var venueLookupKey: VenueLookupKey {
        VenueLookupKey(step: step, query: draft.venueName)
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    @ViewBuilder
    private func optionalDateRow(
        _ title: String,
        enabled: Binding<Bool>,
        date: Binding<Date>
    ) -> some View {
        Toggle(title, isOn: enabled)
        if enabled.wrappedValue {
            DatePicker(title, selection: date, displayedComponents: .date)
                .labelsHidden()
        }
    }

    private func beginCameraCapture() {
        Task {
            let authorization = await photoLibrary.requestAuthorization(for: .addOnly)
            guard authorization != .denied else {
                errorMessage = PhotoLibraryServiceError.accessDenied.localizedDescription
                return
            }
            showsCamera = true
        }
    }

    private func receivePickerItems(_ items: [PhotosPickerItem]) async {
        let identifiers = items.compactMap(\.itemIdentifier)
        guard identifiers.count == items.count else {
            errorMessage = "相簿未回傳完整的資產識別碼，沒有保存任何照片引用。"
            return
        }
        await resolvePickerIdentifiers(identifiers, expansionAttempted: false)
    }

    private func resolvePickerIdentifiers(
        _ identifiers: [String],
        expansionAttempted: Bool
    ) async {
        isProcessingMaterial = true
        let resolution = await PhotoSelectionCoordinator(photoLibrary: photoLibrary)
            .resolve(localIdentifiers: identifiers)
        isProcessingMaterial = false

        switch resolution {
        case let .ready(metadata):
            draft.replacePhotos(with: metadata, availability: .available)
            pendingLimitedIdentifiers = []
            step = .manualForm
            assistance.recognizeAssets(metadata.map(\.localIdentifier))
        case .denied:
            errorMessage = PhotoLibraryServiceError.accessDenied.localizedDescription
        case .needsLimitedLibraryExpansion:
            if expansionAttempted {
                errorMessage = "仍有選取照片未加入可存取集合，沒有保存任何照片引用。"
            } else {
                pendingLimitedIdentifiers = identifiers
                showsLimitedAccessPrompt = true
            }
        case .unavailable:
            errorMessage = "部分選取照片目前不可用，沒有保存任何照片引用。"
        }
    }

    private func expandLimitedLibraryAndRetry() async {
        let identifiers = pendingLimitedIdentifiers
        guard !identifiers.isEmpty else { return }
        isProcessingMaterial = true
        do {
            try await photoLibrary.presentLimitedLibraryPicker()
            isProcessingMaterial = false
            await resolvePickerIdentifiers(identifiers, expansionAttempted: true)
        } catch {
            isProcessingMaterial = false
            errorMessage = error.localizedDescription
        }
    }

    private func receiveCapturedImage(_ image: UIImage) async {
        isProcessingMaterial = true
        do {
            let metadata = try await photoLibrary.saveCapturedImage(image)
            let isAvailable = await photoLibrary.isAssetAvailable(metadata.localIdentifier)
            draft.replacePhotos(
                with: [metadata],
                availability: isAvailable ? .available : .unknown
            )
            step = .manualForm
            assistance.recognizeCapturedImage(image)
        } catch {
            errorMessage = error.localizedDescription
        }
        isProcessingMaterial = false
    }

    private func pasteImageAsSpecifiedCover() async {
        isProcessingMaterial = true
        defer { isProcessingMaterial = false }

        do {
            let coordinator = PasteboardCoverCoordinator(
                pasteboard: imagePasteboard,
                photoLibrary: photoLibrary
            )
            guard let material = try await coordinator.pasteImageAsCoverAfterUserAction() else {
                hasPasteboardImage = false
                errorMessage = "剪貼簿目前沒有可貼上的圖片。"
                return
            }
            draft.applyPastedCover(material)
            resolvedCoverSource = nil
            hasPasteboardImage = false
            step = .manualForm
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func resolveCoverPreview() async {
        let resolution = await CoverSourceResolver(photoLibrary: photoLibrary)
            .resolve(draft.coverResolutionInput)
        draft.applyAvailabilityUpdates(resolution.availabilityUpdates)
        resolvedCoverSource = resolution.source
    }

    private func save(as ingestionState: IngestionState) {
        do {
            let service = ExhibitionCreationService(context: modelContext)
            try service.save(draft.creationInput, ingestionState: ingestionState)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
