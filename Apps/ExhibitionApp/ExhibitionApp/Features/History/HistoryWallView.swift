import ExhibitionPosterLayout
import SwiftData
import SwiftUI

private struct WallLoadKey: Hashable {
    let year: Int?
    let records: [WallRecordLoadKey]
}

private struct WallRecordLoadKey: Hashable {
    let recordID: UUID
    let specifiedCoverIdentifier: String?
    let photoSignatures: [String]
    let generatedTitle: String?
    let generatedSeed: Int?
    let generatedPalette: String?

    @MainActor
    init(record: ExhibitionRecord) {
        recordID = record.id
        specifiedCoverIdentifier = record.coverPhotoIdentifier
        photoSignatures = record.photos
            .sorted {
                if $0.sortOrder == $1.sortOrder {
                    return $0.localIdentifier < $1.localIdentifier
                }
                return $0.sortOrder < $1.sortOrder
            }
            .map { "\($0.sortOrder)|\($0.localIdentifier)" }
        generatedTitle = record.generatedCover?.title
        generatedSeed = record.generatedCover?.seed
        generatedPalette = record.generatedCover?.paletteVersion.rawValue
    }
}

struct HistoryWallView: View {
    @Environment(\.modelContext) private var modelContext

    let result: ExhibitionHistoryQueryResult
    let photoLibrary: any PhotoLibraryServing

    @State private var selectedYear: Int?
    @State private var wallState: YearWallState?
    @State private var entries: [ExhibitionWallEntry] = []
    @State private var loadFailed = false

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    yearHeader

                    if loadFailed {
                        ContentUnavailableView(
                            "展牆暫時無法載入",
                            systemImage: "exclamationmark.triangle"
                        )
                    } else if let wallState, !entries.isEmpty {
                        HangingWallCanvas(
                            entries: entries,
                            wallSeed: wallState.wallSeed,
                            containerWidth: min(
                                348,
                                Double(max(1, proxy.size.width - 32))
                            ),
                            photoLibrary: photoLibrary
                        )
                        .frame(maxWidth: .infinity)
                    } else {
                        ProgressView()
                            .frame(maxWidth: .infinity, minHeight: 180)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
        .task(id: result.years) {
            if selectedYear == nil
                || !result.years.contains(selectedYear ?? Int.min) {
                selectedYear = result.years.first
            }
        }
        .task(id: loadKey) {
            await loadSelectedYear()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    rerollWall()
                } label: {
                    Label("換一種掛法", systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(wallState == nil)
                .accessibilityIdentifier("history-wall-reroll-button")
            }
        }
    }

    private var selectedRecords: [ExhibitionRecord] {
        guard let selectedYear else { return [] }
        return result.orderedRecords(forYear: selectedYear)
    }

    private var loadKey: WallLoadKey {
        WallLoadKey(
            year: selectedYear,
            records: selectedRecords.map(WallRecordLoadKey.init)
        )
    }

    private var yearHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            Menu {
                ForEach(result.years, id: \.self) { year in
                    Button {
                        selectedYear = year
                    } label: {
                        if selectedYear == year {
                            Label("\(year) 年", systemImage: "checkmark")
                        } else {
                            Text("\(year) 年")
                        }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(selectedYear.map { "\($0) 年" } ?? "年份")
                        .font(.title2.bold())
                    Image(systemName: "chevron.down")
                        .font(.caption.bold())
                }
            }
            .accessibilityIdentifier("history-wall-year-menu")

            if let selectedYear {
                Text(
                    YearWallIntroduction.text(
                        year: selectedYear,
                        records: selectedRecords
                    )
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("history-wall-introduction")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 6)
    }

    private func loadSelectedYear() async {
        guard let selectedYear else { return }
        entries = []
        wallState = nil
        loadFailed = false

        do {
            let state = try YearWallStateStore(context: modelContext)
                .state(for: selectedYear)
            let resolvedEntries = await HangingWallRecordAdapter(
                photoLibrary: photoLibrary
            ).entries(
                from: selectedRecords,
                in: modelContext
            )
            guard !Task.isCancelled else { return }
            wallState = state
            entries = resolvedEntries
        } catch {
            guard !Task.isCancelled else { return }
            loadFailed = true
        }
    }

    private func rerollWall() {
        guard let wallState else { return }
        do {
            try YearWallStateStore(context: modelContext).reroll(wallState)
        } catch {
            loadFailed = true
        }
    }
}

private struct HangingWallCanvas: View {
    let entries: [ExhibitionWallEntry]
    let wallSeed: Int
    let containerWidth: Double
    let photoLibrary: any PhotoLibraryServing

    var body: some View {
        let plan = HangingWallEngine().layout(
            items: entries.map(\.item),
            wallSeed: wallSeed,
            containerWidth: containerWidth
        )
        let entriesByID = Dictionary(
            uniqueKeysWithValues: entries.map { ($0.id, $0) }
        )

        HangingWallSurface(plan: plan) { placement in
            let entry = entriesByID[placement.item.id]
            Group {
                if let entry {
                    NavigationLink(
                        value: HistoryRoute.exhibitionDetail(entry.recordID)
                    ) {
                        HangingWallCard(
                            entry: entry,
                            viewportAspectRatio: placement.width
                                / placement.height,
                            targetSize: CGSize(
                                width: CGFloat(placement.width),
                                height: CGFloat(placement.height)
                            ),
                            photoLibrary: photoLibrary
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(entry.displayTitle)
                    .accessibilityIdentifier(
                        "wall-record-\(entry.recordID.uuidString)"
                    )
                } else {
                    HangingWallCard(
                        entry: nil,
                        viewportAspectRatio: placement.width
                            / placement.height,
                        targetSize: CGSize(
                            width: CGFloat(placement.width),
                            height: CGFloat(placement.height)
                        ),
                        photoLibrary: photoLibrary
                    )
                }
            }
        }
        .accessibilityIdentifier("history-hanging-wall")
    }
}

private struct HangingWallCard: View {
    let entry: ExhibitionWallEntry?
    let viewportAspectRatio: Double
    let targetSize: CGSize
    let photoLibrary: any PhotoLibraryServing

    var body: some View {
        Group {
            if let entry {
                switch entry.source {
                case let .photo(localIdentifier, _):
                    HangingWallPhotoCard(
                        localIdentifier: localIdentifier,
                        targetSize: targetSize,
                        photoLibrary: photoLibrary
                    )
                case let .generated(cover):
                    ExhibitionPosterCover(
                        title: cover.title,
                        seed: cover.seed,
                        paletteVersion: cover.paletteVersion,
                        aspectRatio: PosterAspectRatio(width: 3, height: 4),
                        visibleViewportAspectRatio: CGFloat(viewportAspectRatio)
                    )
                }
            } else {
                Color.secondary.opacity(0.12)
            }
        }
    }
}

private struct HangingWallPhotoCard: View {
    @Environment(\.displayScale) private var displayScale

    let localIdentifier: String
    let targetSize: CGSize
    let photoLibrary: any PhotoLibraryServing

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Color.secondary.opacity(0.10)
                    Image(systemName: "photo")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .task(id: localIdentifier) {
            image = nil
            image = await photoLibrary.thumbnail(
                for: localIdentifier,
                targetSize: CGSize(
                    width: targetSize.width * displayScale,
                    height: targetSize.height * displayScale
                )
            )
        }
    }
}
