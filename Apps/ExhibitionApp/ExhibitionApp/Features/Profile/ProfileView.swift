import SwiftData
import SwiftUI

private enum ProfileSheet: String, Identifiable {
    case backfill

    var id: String { rawValue }
}

enum ProfileDestination: String, CaseIterable, Hashable, Identifiable {
    case statistics
    case export
    case needsReview
    case settings

    var id: Self { self }

    var title: String {
        switch self {
        case .statistics: "統計"
        case .settings: "設定"
        case .export: "匯出"
        case .needsReview: "待整理"
        }
    }

    var systemImage: String {
        switch self {
        case .statistics: "chart.bar"
        case .settings: "gearshape"
        case .export: "square.and.arrow.up"
        case .needsReview: "tray.full"
        }
    }

}

struct ProfileView: View {
    @Query private var pendingDrafts: [ExhibitionRecord]

    private let photoLibrary: any PhotoLibraryServing
    private let textRecognizer: any TextRecognitionServing

    @State private var presentedSheet: ProfileSheet?
    @State private var photoAuthorization: PhotoLibraryAuthorizationStatus

    init(
        photoLibrary: any PhotoLibraryServing,
        textRecognizer: any TextRecognitionServing
    ) {
        self.photoLibrary = photoLibrary
        self.textRecognizer = textRecognizer
        _photoAuthorization = State(
            initialValue: photoLibrary.authorizationStatus(for: .readWrite)
        )
        _pendingDrafts = Query(NeedsReviewQueueQuery.descriptor())
    }

    var body: some View {
        List {
            if BackfillEntryPolicy.isVisible(for: photoAuthorization) {
                Section("展歷") {
                    Button {
                        presentedSheet = .backfill
                    } label: {
                        Label("回填過去的展覽", systemImage: "photo.stack")
                    }
                    .accessibilityIdentifier("profile-backfill-entry")
                }
            }

            Section("個人") {
                ForEach(ProfileDestination.allCases) { destination in
                    NavigationLink(value: destination) {
                        HStack {
                            Label(
                                destination.title,
                                systemImage: destination.systemImage
                            )
                            Spacer()
                            if destination == .needsReview {
                                Text("\(pendingDrafts.count)")
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                                    .accessibilityLabel(
                                        "\(pendingDrafts.count) 筆待處理"
                                    )
                            }
                        }
                    }
                    .accessibilityIdentifier("profile-\(destination.rawValue)-entry")
                }
            }
        }
        .navigationTitle("個人")
        .task {
            refreshPhotoAuthorization()
        }
        .sheet(
            item: $presentedSheet,
            onDismiss: refreshPhotoAuthorization
        ) { _ in
            BackfillFlow(
                photoLibrary: photoLibrary,
                textRecognizer: textRecognizer
            )
        }
        .navigationDestination(for: ProfileDestination.self) { destination in
            switch destination {
            case .statistics:
                StatisticsView()
            case .export:
                ExportView()
            case .needsReview:
                NeedsReviewQueueView(
                    photoLibrary: photoLibrary,
                    textRecognizer: textRecognizer
                )
            case .settings:
                AppSettingsView(photoLibrary: photoLibrary)
            }
        }
    }

    private func refreshPhotoAuthorization() {
        photoAuthorization = photoLibrary.authorizationStatus(for: .readWrite)
    }
}
