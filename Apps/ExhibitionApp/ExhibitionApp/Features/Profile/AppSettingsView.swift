import SwiftUI
import UIKit

struct AppVersionInfo: Equatable {
    let version: String
    let build: String

    static func current(bundle: Bundle = .main) -> AppVersionInfo {
        AppVersionInfo(
            version: bundle.object(
                forInfoDictionaryKey: "CFBundleShortVersionString"
            ) as? String ?? "—",
            build: bundle.object(
                forInfoDictionaryKey: "CFBundleVersion"
            ) as? String ?? "—"
        )
    }
}

struct AppSettingsView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    private let photoLibrary: any PhotoLibraryServing
    private let versionInfo: AppVersionInfo

    @State private var photoAuthorization: PhotoLibraryAuthorizationStatus

    init(
        photoLibrary: any PhotoLibraryServing,
        versionInfo: AppVersionInfo = .current()
    ) {
        self.photoLibrary = photoLibrary
        self.versionInfo = versionInfo
        _photoAuthorization = State(
            initialValue: photoLibrary.authorizationStatus(for: .readWrite)
        )
    }

    var body: some View {
        Form {
            Section("照片權限") {
                LabeledContent(
                    "目前狀態",
                    value: photoAuthorization.settingsDisplayName
                )
                Button("前往系統設定") {
                    guard let url = URL(
                        string: UIApplication.openSettingsURLString
                    ) else {
                        return
                    }
                    openURL(url)
                }
                .accessibilityIdentifier("settings-open-system-button")
            }

            Section("版本") {
                LabeledContent("App 版本", value: versionInfo.version)
                LabeledContent("Build", value: versionInfo.build)
            }
        }
        .navigationTitle("設定")
        .task {
            refreshPhotoAuthorization()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            refreshPhotoAuthorization()
        }
    }

    private func refreshPhotoAuthorization() {
        photoAuthorization = photoLibrary.authorizationStatus(
            for: .readWrite
        )
    }
}

private extension PhotoLibraryAuthorizationStatus {
    var settingsDisplayName: String {
        switch self {
        case .notDetermined:
            "尚未決定"
        case .full:
            "完整存取"
        case .limited:
            "有限存取"
        case .denied:
            "已拒絕"
        }
    }
}
