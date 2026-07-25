import SwiftUI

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
}

struct ProfileView: View {
    var body: some View {
        List(ProfileDestination.allCases) { destination in
            NavigationLink(value: destination) {
                Label(destination.title, systemImage: destination.systemImage)
            }
            .disabled(true)
            .accessibilityIdentifier("profile-\(destination.rawValue)-entry")
        }
        .navigationTitle("個人")
        .navigationDestination(for: ProfileDestination.self) { destination in
            ContentUnavailableView(
                destination.title,
                systemImage: destination.systemImage,
                description: Text("此功能將在後續步驟實作。")
            )
        }
    }
}
