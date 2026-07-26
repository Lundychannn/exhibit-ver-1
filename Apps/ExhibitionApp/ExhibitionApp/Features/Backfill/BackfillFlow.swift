import SwiftData
import SwiftUI

private enum BackfillStep {
    case browse
    case review
    case finished
}

private struct BackfillVenueLookupKey: Hashable {
    let groupID: Date?
    let query: String
}

struct BackfillFlow: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var existingPhotoReferences: [PhotoReferenceRecord]

    private let photoLibrary: any PhotoLibraryServing
    private let calendar: Calendar

    @State private var assistance: ManualEntryAssistance
    @State private var step = BackfillStep.browse
    @State private var authorization = PhotoLibraryAuthorizationStatus.notDetermined
    @State private var currentMonth: Date
    @State private var monthAssets: [PhotoAssetMetadata] = []
    @State private var selectedAssets: [String: PhotoAssetMetadata] = [:]
    @State private var groups: [BackfillPhotoGroup] = []
    @State private var currentGroupIndex = 0
    @State private var currentDraft = BackfillGroupDraft()
    @State private var isLoading = false
    @State private var isManagingLimitedLibrary = false
    @State private var createdCount = 0
    @State private var draftCount = 0
    @State private var errorMessage: String?

    private let columns = [
        GridItem(.adaptive(minimum: 96, maximum: 150), spacing: 6),
    ]

    init(
        photoLibrary: any PhotoLibraryServing = PhotoKitLibraryService(),
        textRecognizer: any TextRecognitionServing = VisionTextRecognitionService(),
        calendar: Calendar = .current
    ) {
        self.photoLibrary = photoLibrary
        self.calendar = calendar
        _currentMonth = State(
            initialValue: calendar.dateInterval(of: .month, for: .now)?.start ?? .now
        )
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
                        Button(step == .finished ? "關閉" : "取消") {
                            dismiss()
                        }
                    }
                    if step == .browse {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("確認 \(selectedAssets.count) 張") {
                                beginReview()
                            }
                            .disabled(selectedAssets.isEmpty || isLoading)
                            .accessibilityIdentifier("backfill-review-selection-button")
                        }
                    }
                }
        }
        .task(id: currentMonth) {
            await loadCurrentMonth()
        }
        .task(id: venueLookupKey) {
            guard step == .review else {
                assistance.clearVenueSuggestions()
                return
            }
            await assistance.updateVenueSuggestions(
                for: currentDraft.venueName,
                in: modelContext
            )
        }
        .onDisappear {
            assistance.cancel()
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
        case .browse:
            browser
        case .review:
            groupReview
        case .finished:
            completion
        }
    }

    private var browser: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                monthNavigation

                if BackfillEntryPolicy.showsLimitedLibraryManagement(
                    for: authorization
                ) {
                    limitedLibraryCard
                }

                if !selectedAssets.isEmpty {
                    HStack {
                        Text("已跨月份選取 \(selectedAssets.count) 張")
                            .font(.subheadline)
                        Spacer()
                        Button("清除") {
                            selectedAssets = [:]
                        }
                    }
                }

                if isLoading {
                    ProgressView("載入相簿…")
                        .frame(maxWidth: .infinity, minHeight: 160)
                } else if monthAssets.isEmpty {
                    ContentUnavailableView(
                        "本月沒有可選照片",
                        systemImage: "photo.on.rectangle",
                        description: Text("可切換其他月份；已用於展歷的照片不會重複顯示。")
                    )
                    .frame(minHeight: 260)
                } else {
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(monthAssets) { asset in
                            Button {
                                toggle(asset)
                            } label: {
                                BackfillAssetCell(
                                    asset: asset,
                                    isSelected: selectedAssets[
                                        asset.localIdentifier
                                    ] != nil,
                                    photoLibrary: photoLibrary
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(
                                selectedAssets[asset.localIdentifier] == nil
                                    ? "選取照片"
                                    : "取消選取照片"
                            )
                            .accessibilityIdentifier(
                                "backfill-asset-\(asset.localIdentifier)"
                            )
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private var monthNavigation: some View {
        HStack {
            Button {
                moveMonth(by: -1)
            } label: {
                Label("上一個月", systemImage: "chevron.left")
                    .labelStyle(.iconOnly)
            }
            .accessibilityIdentifier("backfill-previous-month-button")

            Spacer()

            Text(currentMonth, format: .dateTime.year().month(.wide))
                .font(.headline)
                .accessibilityIdentifier("backfill-current-month")

            Spacer()

            Button {
                moveMonth(by: 1)
            } label: {
                Label("下一個月", systemImage: "chevron.right")
                    .labelStyle(.iconOnly)
            }
            .disabled(!canMoveToNextMonth)
            .accessibilityIdentifier("backfill-next-month-button")
        }
    }

    private var limitedLibraryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("目前只瀏覽獲准存取的照片")
                .font(.headline)
            Text("管理可存取範圍後會整批重新載入目前月份，跨月選取不會清除。")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button("管理可存取照片") {
                Task { await manageLimitedLibrary() }
            }
            .disabled(isManagingLimitedLibrary)
            .accessibilityIdentifier("backfill-manage-limited-button")
        }
        .padding(12)
        .background(.secondary.opacity(0.08), in: .rect(cornerRadius: 12))
    }

    private var groupReview: some View {
        Form {
            if let group = currentGroup {
                Section {
                    LabeledContent(
                        "進度",
                        value: "\(currentGroupIndex + 1) / \(groups.count)"
                    )
                    LabeledContent("推定觀展日期") {
                        Text(group.day, format: .dateTime.year().month().day())
                    }
                    LabeledContent("照片", value: "\(group.assets.count) 張")

                    ScrollView(.horizontal) {
                        LazyHStack(spacing: 8) {
                            ForEach(group.assets) { asset in
                                BackfillAssetCell(
                                    asset: asset,
                                    isSelected: false,
                                    photoLibrary: photoLibrary
                                )
                                .frame(width: 92, height: 92)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }

                Section("展覽") {
                    TextField("展名（可空）", text: $currentDraft.title)
                        .accessibilityIdentifier("backfill-title-field")
                    if !assistance.ocrCandidates.title.isEmpty {
                        CandidateChipRow(
                            label: "展名辨識候選",
                            candidates: assistance.ocrCandidates.title,
                            accessibilityPrefix: "backfill-ocr-title-candidate"
                        ) { candidate in
                            currentDraft.title = candidate
                        }
                    }

                    TextField("場館（可空）", text: $currentDraft.venueName)
                        .accessibilityIdentifier("backfill-venue-field")
                    if !assistance.ocrCandidates.venue.isEmpty {
                        CandidateChipRow(
                            label: "場館辨識候選",
                            candidates: assistance.ocrCandidates.venue,
                            accessibilityPrefix: "backfill-ocr-venue-candidate"
                        ) { candidate in
                            currentDraft.venueName = candidate
                        }
                    }
                    if !assistance.venueSuggestions.isEmpty {
                        CandidateChipRow(
                            label: "個人場館",
                            candidates: assistance.venueSuggestions.map(\.canonicalName),
                            accessibilityPrefix: "backfill-venue-candidate"
                        ) { canonicalName in
                            guard let suggestion = assistance.venueSuggestions.first(
                                where: { $0.canonicalName == canonicalName }
                            ) else { return }
                            assistance.selectVenue(suggestion)
                            currentDraft.venueName = suggestion.canonicalName
                        }
                    }
                }

                Section {
                    Text(reviewOutcomeDescription)
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    Button("確認建立") {
                        saveCurrentGroup()
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("backfill-save-group-button")

                    Button("跳過這組", role: .cancel) {
                        advancePastCurrentGroup()
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("backfill-skip-group-button")
                }
            }
        }
    }

    private var completion: some View {
        ContentUnavailableView {
            Label("回填完成", systemImage: "checkmark.circle")
        } description: {
            Text("已建立 \(createdCount) 筆，其中 \(draftCount) 筆送往待整理。")
        } actions: {
            Button("完成") {
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("backfill-finish-button")
        }
    }

    private var navigationTitle: String {
        switch step {
        case .browse: "回填過去的展覽"
        case .review: "逐組確認"
        case .finished: "完成"
        }
    }

    private var currentGroup: BackfillPhotoGroup? {
        groups.indices.contains(currentGroupIndex)
            ? groups[currentGroupIndex]
            : nil
    }

    private var venueLookupKey: BackfillVenueLookupKey {
        BackfillVenueLookupKey(
            groupID: currentGroup?.id,
            query: currentDraft.venueName
        )
    }

    private var reviewOutcomeDescription: String {
        let ingestionState = BackfillGroupCreationMapper.ingestionState(
            for: currentDraft
        )
        return ingestionState == .complete
            ? "展名與場館齊全，將建立為完整記錄。"
            : "展名或場館留空，將先存入待整理。"
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private var existingIdentifiers: Set<String> {
        Set(existingPhotoReferences.map(\.localIdentifier))
    }

    private var canMoveToNextMonth: Bool {
        let thisMonth = calendar.dateInterval(of: .month, for: .now)?.start ?? .now
        return currentMonth < thisMonth
    }

    private func moveMonth(by value: Int) {
        guard let month = calendar.date(
            byAdding: .month,
            value: value,
            to: currentMonth
        ) else {
            return
        }
        currentMonth = month
    }

    private func loadCurrentMonth() async {
        isLoading = true
        defer { isLoading = false }

        if authorization == .notDetermined {
            authorization = await photoLibrary.requestAuthorization(for: .readWrite)
        } else {
            authorization = photoLibrary.authorizationStatus(for: .readWrite)
        }

        guard BackfillEntryPolicy.isVisible(for: authorization) else {
            dismiss()
            return
        }
        guard let interval = calendar.dateInterval(
            of: .month,
            for: currentMonth
        ) else {
            monthAssets = []
            return
        }

        let assets = await photoLibrary.assets(in: interval)
        guard !Task.isCancelled else { return }
        monthAssets = assets.filter {
            !existingIdentifiers.contains($0.localIdentifier)
        }
    }

    private func manageLimitedLibrary() async {
        isManagingLimitedLibrary = true
        defer { isManagingLimitedLibrary = false }

        do {
            try await photoLibrary.presentLimitedLibraryPicker()
            authorization = photoLibrary.authorizationStatus(for: .readWrite)
            await loadCurrentMonth()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func toggle(_ asset: PhotoAssetMetadata) {
        if selectedAssets[asset.localIdentifier] == nil {
            selectedAssets[asset.localIdentifier] = asset
        } else {
            selectedAssets[asset.localIdentifier] = nil
        }
    }

    private func beginReview() {
        groups = BackfillPhotoGrouper.groups(
            from: Array(selectedAssets.values),
            calendar: calendar
        )
        guard !groups.isEmpty else {
            errorMessage = "選取照片沒有可用的拍攝日期。"
            return
        }
        currentGroupIndex = 0
        step = .review
        prepareCurrentGroup()
    }

    private func prepareCurrentGroup() {
        currentDraft = BackfillGroupDraft()
        assistance.clearVenueSuggestions()
        if let group = currentGroup {
            assistance.recognizeAssets(group.assets.map(\.localIdentifier))
        }
    }

    private func saveCurrentGroup() {
        guard let group = currentGroup else { return }
        let ingestionState = BackfillGroupCreationMapper.ingestionState(
            for: currentDraft
        )

        do {
            try ExhibitionCreationService(context: modelContext).save(
                BackfillGroupCreationMapper.input(
                    for: group,
                    draft: currentDraft
                ),
                ingestionState: ingestionState
            )
            createdCount += 1
            if ingestionState == .needsReview {
                draftCount += 1
            }
            advancePastCurrentGroup()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func advancePastCurrentGroup() {
        assistance.cancel()
        if currentGroupIndex + 1 < groups.count {
            currentGroupIndex += 1
            prepareCurrentGroup()
        } else {
            step = .finished
        }
    }
}

private struct BackfillAssetCell: View {
    @Environment(\.displayScale) private var displayScale

    let asset: PhotoAssetMetadata
    let isSelected: Bool
    let photoLibrary: any PhotoLibraryServing

    @State private var image: UIImage?
    @State private var didFinishLoading = false

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topTrailing) {
                Group {
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                    } else if didFinishLoading {
                        Image(systemName: "photo.badge.exclamationmark")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(.secondary.opacity(0.08))
                    } else {
                        ProgressView()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(.secondary.opacity(0.08))
                    }
                }

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, Color.accentColor)
                        .padding(6)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
            .task(id: asset.localIdentifier) {
                image = await photoLibrary.thumbnail(
                    for: asset.localIdentifier,
                    targetSize: CGSize(
                        width: proxy.size.width * displayScale,
                        height: proxy.size.height * displayScale
                    )
                )
                didFinishLoading = true
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 8))
    }
}
