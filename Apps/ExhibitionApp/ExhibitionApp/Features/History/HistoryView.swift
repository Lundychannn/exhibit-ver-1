import SwiftData
import SwiftUI

private enum HistorySheet: String, Identifiable {
    case filters
    case backfill

    var id: String { rawValue }
}

enum HistoryDisplayMode: String, CaseIterable, Identifiable {
    case wall
    case list

    var id: Self { self }

    var displayName: String {
        switch self {
        case .wall: "牆"
        case .list: "列表"
        }
    }
}

struct HistoryView: View {
    @Query private var exhibitions: [ExhibitionRecord]
    @AppStorage(BackfillOnboardingPreference.didRespondKey)
    private var didRespondToBackfillOnboarding = false

    let photoLibrary: any PhotoLibraryServing
    let textRecognizer: any TextRecognitionServing

    @State private var displayMode = HistoryDisplayMode.wall
    @State private var filter = ExhibitionHistoryFilter()
    @State private var searchText = ""
    @State private var presentedSheet: HistorySheet?
    @State private var photoAuthorization: PhotoLibraryAuthorizationStatus

    init(
        photoLibrary: any PhotoLibraryServing,
        textRecognizer: any TextRecognitionServing
    ) {
        self.photoLibrary = photoLibrary
        self.textRecognizer = textRecognizer
        _exhibitions = Query(ExhibitionHistoryQuery.descriptor())
        _photoAuthorization = State(
            initialValue: photoLibrary.authorizationStatus(for: .readWrite)
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("展歷顯示方式", selection: $displayMode) {
                ForEach(HistoryDisplayMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .accessibilityIdentifier("history-display-mode")

            Divider()

            switch displayMode {
            case .wall:
                wallContent
            case .list:
                listContent
            }
        }
        .navigationTitle("展歷")
        .task {
            refreshPhotoAuthorization()
        }
        .sheet(
            item: $presentedSheet,
            onDismiss: refreshPhotoAuthorization
        ) { destination in
            switch destination {
            case .filters:
                HistoryFilterSheet(
                    filter: $filter,
                    venues: venueOptions
                )
            case .backfill:
                BackfillFlow(
                    photoLibrary: photoLibrary,
                    textRecognizer: textRecognizer
                )
            }
        }
    }

    @ViewBuilder
    private var wallContent: some View {
        let result = ExhibitionHistoryQuery.result(records: exhibitions)

        if exhibitions.isEmpty {
            emptyLibrary
        } else if result.years.isEmpty {
            ContentUnavailableView(
                "尚無可展示的年份",
                systemImage: "rectangle.portrait.on.rectangle.portrait",
                description: Text("完成一筆含觀展日期的「看過」記錄後，展牆會出現在這裡。")
            )
        } else {
            HistoryWallView(
                result: result,
                photoLibrary: photoLibrary
            )
        }
    }

    private var listContent: some View {
        listBody
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: Text("搜尋展名或場館")
            )
            .toolbar {
                listToolbar
            }
    }

    @ViewBuilder
    private var listBody: some View {
        let result = queryResult

        if exhibitions.isEmpty {
            emptyLibrary
        } else if result.groups.isEmpty {
            emptyResult
        } else {
            HistoryGroupedList(
                groups: result.groups,
                years: result.years,
                firstGroupID: result.firstGroupID(forYear:),
                photoLibrary: photoLibrary
            )
        }
    }

    @ToolbarContentBuilder
    private var listToolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button {
                presentedSheet = .filters
            } label: {
                HStack(spacing: 4) {
                    Image(
                        systemName: filter.isActive
                            ? "line.3.horizontal.decrease.circle.fill"
                            : "line.3.horizontal.decrease.circle"
                    )
                    if filter.isActive {
                        Text(activeFilterSummary)
                            .font(.caption)
                            .lineLimit(1)
                    }
                }
            }
            .accessibilityLabel(filterAccessibilityLabel)
            .accessibilityIdentifier("history-filter-button")

            if filter.isActive {
                Button("清除") {
                    filter.clear()
                }
                .accessibilityIdentifier("history-clear-filter-button")
            }
        }
    }

    private var queryResult: ExhibitionHistoryQueryResult {
        ExhibitionHistoryQuery.result(
            records: exhibitions,
            filter: filter,
            searchText: searchText
        )
    }

    private var venueOptions: [ExhibitionVenueFilterOption] {
        ExhibitionHistoryQuery.venueOptions(from: exhibitions)
    }

    private var filterAccessibilityLabel: String {
        guard filter.isActive else { return "篩選" }
        return "篩選，\(activeFilterSummary)"
    }

    private var activeFilterSummary: String {
        var parts: [String] = []

        if !filter.statuses.isEmpty {
            let names = ExhibitionStatus.allCases
                .filter(filter.statuses.contains)
                .map(\.displayName)
            parts.append(names.joined(separator: "/"))
        }

        if !filter.venueKeys.isEmpty {
            let venueNames = venueOptions
                .filter { filter.venueKeys.contains($0.normalizedKey) }
                .map(\.displayName)
            parts.append(venueNames.joined(separator: "/"))
        }

        if !filter.ratings.isEmpty {
            let ratings = filter.ratings
                .sorted()
                .map(String.init)
                .joined(separator: "/")
            parts.append("\(ratings)★")
        }

        return parts.joined(separator: " · ")
    }

    private var emptyLibrary: some View {
        ScrollView {
            VStack(spacing: 20) {
                if BackfillOnboardingPreference.shouldOffer(
                    recordCount: exhibitions.count,
                    didRespond: didRespondToBackfillOnboarding,
                    authorization: photoAuthorization
                ) {
                    BackfillPromptCard(
                        onStart: {
                            didRespondToBackfillOnboarding = true
                            presentedSheet = .backfill
                        },
                        onSkip: {
                            didRespondToBackfillOnboarding = true
                        }
                    )
                }

                ContentUnavailableView(
                    "展歷尚未建立",
                    systemImage: "photo.on.rectangle.angled",
                    description: Text("點選下方「記錄」開始建立第一個展覽。")
                )
                .accessibilityIdentifier("history-empty-state")
            }
            .padding(16)
        }
    }

    private var emptyResult: some View {
        ContentUnavailableView {
            Label("找不到符合的展覽", systemImage: "magnifyingglass")
        } description: {
            Text("搜尋與篩選會同時套用。")
        } actions: {
            Button("清除搜尋與篩選") {
                searchText = ""
                filter.clear()
            }
        }
        .accessibilityIdentifier("history-empty-result")
    }

    private func refreshPhotoAuthorization() {
        photoAuthorization = photoLibrary.authorizationStatus(for: .readWrite)
    }
}
