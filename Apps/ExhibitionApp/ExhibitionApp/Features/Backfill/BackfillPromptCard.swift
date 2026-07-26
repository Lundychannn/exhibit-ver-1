import SwiftUI

struct BackfillPromptCard: View {
    let onStart: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("從過去照片建立展歷", systemImage: "photo.stack")
                .font(.headline)
            Text("按拍攝日期挑選照片，再逐日確認為展覽記錄。現在跳過也能稍後從個人頁再進入。")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack {
                Button("開始回填", action: onStart)
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("backfill-onboarding-start-button")
                Button("跳過", action: onSkip)
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("backfill-onboarding-skip-button")
            }
        }
        .padding(16)
        .background(.secondary.opacity(0.08), in: .rect(cornerRadius: 14))
        .accessibilityIdentifier("backfill-onboarding-card")
    }
}
