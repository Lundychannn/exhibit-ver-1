import PhotosUI
import SwiftData
import SwiftUI

struct PhotoAdditionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let exhibition: ExhibitionRecord
    let photoLibrary: any PhotoLibraryServing

    @State private var suggestedAssets: [PhotoAssetMetadata] = []
    @State private var selectedAssets: [String: PhotoAssetMetadata] = [:]
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var pendingLimitedIdentifiers: [String] = []
    @State private var isLoadingSuggestions = true
    @State private var isProcessing = false
    @State private var showsLimitedAccessPrompt = false
    @State private var errorMessage: String?

    private let columns = [
        GridItem(.adaptive(minimum: 96, maximum: 150), spacing: 6),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    suggestionSection
                    fullLibrarySection
                }
                .padding(16)
            }
            .navigationTitle("補充照片")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("加入 \(selectedAssets.count) 張") {
                        addSelectedAssets()
                    }
                    .disabled(selectedAssets.isEmpty || isProcessing)
                    .accessibilityIdentifier("photo-add-confirm-button")
                }
            }
            .overlay {
                if isProcessing {
                    ProgressView("處理照片中…")
                        .padding()
                }
            }
        }
        .task {
            await loadSuggestions()
        }
        .onChange(of: pickerItems) { _, items in
            guard !items.isEmpty else { return }
            Task { await receivePickerItems(items) }
        }
        .alert("需要調整有限照片權限", isPresented: $showsLimitedAccessPrompt) {
            Button("管理可存取照片") {
                Task { await expandLimitedLibraryAndRetry() }
            }
            Button("取消", role: .cancel) {
                pendingLimitedIdentifiers = []
            }
        } message: {
            Text("請把剛選取的照片加入此 App 的可存取集合，再保存引用。")
        }
        .alert("無法加入照片", isPresented: errorIsPresented) {
            Button("好", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "請稍後再試。")
        }
    }

    @ViewBuilder
    private var suggestionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("觀展日前後一天")
                .font(.headline)
            if exhibition.visitDate == nil {
                Text("這筆展覽沒有觀展日期，請使用完整相簿。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else if isLoadingSuggestions {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 100)
            } else if suggestedAssets.isEmpty {
                Text("目前可存取的相簿中沒有日期相鄰照片。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(suggestedAssets) { asset in
                        Button {
                            toggle(asset)
                        } label: {
                            SuggestedPhotoCell(
                                asset: asset,
                                isSelected: selectedAssets[
                                    asset.localIdentifier
                                ] != nil,
                                photoLibrary: photoLibrary
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier(
                            "suggested-photo-\(asset.localIdentifier)"
                        )
                    }
                }
            }
        }
    }

    private var fullLibrarySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("完整相簿")
                .font(.headline)
            PhotosPicker(
                selection: $pickerItems,
                maxSelectionCount: nil,
                selectionBehavior: .ordered,
                matching: .images,
                preferredItemEncoding: .current,
                photoLibrary: .shared()
            ) {
                Label("從完整相簿選取", systemImage: "photo.on.rectangle")
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("photo-add-full-library-button")

            if !selectedAssets.isEmpty {
                Text("已選 \(selectedAssets.count) 張")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var existingIdentifiers: Set<String> {
        Set(exhibition.photos.map(\.localIdentifier))
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private func loadSuggestions() async {
        defer { isLoadingSuggestions = false }
        guard let window = PhotoSuggestionWindow(
            visitDate: exhibition.visitDate
        ) else {
            return
        }
        let authorization = await photoLibrary.requestAuthorization(
            for: .readWrite
        )
        guard authorization != .denied else { return }
        let assets = await photoLibrary.assets(in: window.interval)
        guard !Task.isCancelled else { return }
        suggestedAssets = assets.filter {
            !existingIdentifiers.contains($0.localIdentifier)
        }
    }

    private func toggle(_ asset: PhotoAssetMetadata) {
        if selectedAssets[asset.localIdentifier] == nil {
            selectedAssets[asset.localIdentifier] = asset
        } else {
            selectedAssets[asset.localIdentifier] = nil
        }
    }

    private func receivePickerItems(_ items: [PhotosPickerItem]) async {
        let identifiers = items.compactMap(\.itemIdentifier)
        guard identifiers.count == items.count else {
            errorMessage = "相簿未回傳完整資產識別碼。"
            return
        }
        await resolvePickerIdentifiers(
            identifiers,
            expansionAttempted: false
        )
    }

    private func resolvePickerIdentifiers(
        _ identifiers: [String],
        expansionAttempted: Bool
    ) async {
        isProcessing = true
        let resolution = await PhotoSelectionCoordinator(
            photoLibrary: photoLibrary
        ).resolve(localIdentifiers: identifiers)
        isProcessing = false

        switch resolution {
        case let .ready(metadata):
            for asset in metadata
                where !existingIdentifiers.contains(asset.localIdentifier) {
                selectedAssets[asset.localIdentifier] = asset
            }
            pendingLimitedIdentifiers = []
        case .denied:
            errorMessage = PhotoLibraryServiceError.accessDenied
                .localizedDescription
        case .needsLimitedLibraryExpansion:
            if expansionAttempted {
                errorMessage = "仍有照片未加入可存取集合。"
            } else {
                pendingLimitedIdentifiers = identifiers
                showsLimitedAccessPrompt = true
            }
        case .unavailable:
            errorMessage = "部分選取照片目前不可用。"
        }
    }

    private func expandLimitedLibraryAndRetry() async {
        let identifiers = pendingLimitedIdentifiers
        guard !identifiers.isEmpty else { return }
        isProcessing = true
        do {
            try await photoLibrary.presentLimitedLibraryPicker()
            isProcessing = false
            await resolvePickerIdentifiers(
                identifiers,
                expansionAttempted: true
            )
        } catch {
            isProcessing = false
            errorMessage = error.localizedDescription
        }
    }

    private func addSelectedAssets() {
        isProcessing = true
        defer { isProcessing = false }
        do {
            let ordered = selectedAssets.values.sorted {
                let lhsDate = $0.creationDate ?? .distantFuture
                let rhsDate = $1.creationDate ?? .distantFuture
                if lhsDate == rhsDate {
                    return $0.localIdentifier < $1.localIdentifier
                }
                return lhsDate < rhsDate
            }
            let inserted = try ExhibitionDetailService(context: modelContext)
                .addPhotoReferences(from: ordered, to: exhibition)
            if inserted.isEmpty {
                errorMessage = "選取照片已存在於展歷，沒有新增引用。"
            } else {
                dismiss()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct SuggestedPhotoCell: View {
    @Environment(\.displayScale) private var displayScale

    let asset: PhotoAssetMetadata
    let isSelected: Bool
    let photoLibrary: any PhotoLibraryServing

    @State private var image: UIImage?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topTrailing) {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Color.secondary.opacity(0.12)
                    ProgressView()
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
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 8))
    }
}
