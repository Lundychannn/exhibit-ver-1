import SwiftUI

enum AppTab: Hashable, CaseIterable {
    case history
    case record
    case profile
}

enum AppSheet: Identifiable {
    case manualEntry

    var id: Self { self }
}

enum HistoryRoute: Hashable {
    case exhibitionDetail(UUID)
}

struct AppShellNavigationState {
    var selectedTab: AppTab = .history
    var historyPath = NavigationPath()
    var profilePath = NavigationPath()
    var presentedSheet: AppSheet?

    mutating func requestSelection(_ requestedTab: AppTab) {
        guard requestedTab != .record else {
            presentedSheet = .manualEntry
            return
        }
        selectedTab = requestedTab
    }
}

struct AppShell: View {
    @State private var navigation = AppShellNavigationState()
    @State private var isManualEntryPresented = false
    private let photoLibrary: any PhotoLibraryServing
    private let textRecognizer: any TextRecognitionServing

    init(
        photoLibrary: any PhotoLibraryServing = PhotoKitLibraryService(),
        textRecognizer: any TextRecognitionServing = VisionTextRecognitionService()
    ) {
        self.photoLibrary = photoLibrary
        self.textRecognizer = textRecognizer
    }

    var body: some View {
        TabView(selection: tabSelection) {
            Tab("展歷", systemImage: "rectangle.grid.1x2", value: AppTab.history) {
                NavigationStack(path: $navigation.historyPath) {
                    HistoryView(
                        photoLibrary: photoLibrary,
                        textRecognizer: textRecognizer
                    )
                        .navigationDestination(for: HistoryRoute.self) { route in
                            switch route {
                            case let .exhibitionDetail(recordID):
                                ExhibitionDetailView(
                                    recordID: recordID,
                                    photoLibrary: photoLibrary
                                )
                            }
                        }
                }
            }

            Tab("記錄", systemImage: "plus.circle.fill", value: AppTab.record) {
                Color.clear
                    .accessibilityHidden(true)
            }

            Tab("個人", systemImage: "person.crop.circle", value: AppTab.profile) {
                NavigationStack(path: $navigation.profilePath) {
                    ProfileView(
                        photoLibrary: photoLibrary,
                        textRecognizer: textRecognizer
                    )
                }
            }
        }
        .sheet(
            isPresented: $isManualEntryPresented,
            onDismiss: { navigation.presentedSheet = nil }
        ) {
            ManualEntryFlow(
                photoLibrary: photoLibrary,
                textRecognizer: textRecognizer
            )
        }
    }

    private var tabSelection: Binding<AppTab> {
        Binding(
            get: { navigation.selectedTab },
            set: { requestedTab in
                navigation.requestSelection(requestedTab)
                if requestedTab == .record {
                    isManualEntryPresented = true
                }
            }
        )
    }
}
