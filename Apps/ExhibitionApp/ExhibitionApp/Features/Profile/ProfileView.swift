import SwiftUI

private enum ProfileSheet: String, Identifiable {
    case backfill

    var id: String { rawValue }
}

enum ProfileDestination: String, CaseIterable, Hashable, Identifiable {
    case statistics
    case settings
    case export
    case needsReview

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

    var isEnabled: Bool {
        switch self {
        case .statistics, .export:
            true
        case .settings, .needsReview:
            false
        }
    }
}

struct ProfileView: View {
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
                        Label(destination.title, systemImage: destination.systemImage)
                    }
                    .disabled(!destination.isEnabled)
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
            case .settings, .needsReview:
                ContentUnavailableView(
                    destination.title,
                    systemImage: destination.systemImage,
                    description: Text("此功能將在後續步驟實作。")
                )
            }
        }
    }

    private func refreshPhotoAuthorization() {
        photoAuthorization = photoLibrary.authorizationStatus(for: .readWrite)
    }
}
