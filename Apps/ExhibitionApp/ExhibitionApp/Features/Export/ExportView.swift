import SwiftData
import SwiftUI
import UIKit

struct ExportView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var shareItem: ExportShareItem?
    @State private var errorMessage: String?

    var body: some View {
        List {
            Section {
                Text("檔案只在本機產生，App 不會把資料傳送到網路。")
                    .foregroundStyle(.secondary)
            }

            Section("選擇格式") {
                exportButton(
                    format: .json,
                    description: "完整展覽、場館、標籤、照片引用、封面描述與展牆種子"
                )
                exportButton(
                    format: .csv,
                    description: "一行一展的扁平表，適合試算表工具"
                )
            }
        }
        .navigationTitle("匯出")
        .sheet(item: $shareItem) { item in
            SystemShareSheet(activityItems: [item.url])
        }
        .alert(
            "無法產生匯出檔案",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )
        ) {
            Button("好", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func exportButton(
        format: ExhibitionExportFormat,
        description: String
    ) -> some View {
        Button {
            generateAndShare(format)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Label(
                    "匯出 \(format.displayName)",
                    systemImage: format == .json
                        ? "curlybraces"
                        : "tablecells"
                )
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityIdentifier("export-\(format.rawValue)-button")
    }

    private func generateAndShare(_ format: ExhibitionExportFormat) {
        do {
            let url = try ExhibitionExportService(
                context: modelContext
            ).write(format: format)
            shareItem = ExportShareItem(url: url)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct ExportShareItem: Identifiable {
    let url: URL

    var id: URL { url }
}

private struct SystemShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(
        context: Context
    ) -> UIActivityViewController {
        UIActivityViewController(
            activityItems: activityItems,
            applicationActivities: nil
        )
    }

    func updateUIViewController(
        _ uiViewController: UIActivityViewController,
        context: Context
    ) {}
}
