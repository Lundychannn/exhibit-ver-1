import ExhibitionPosterLayout
import SwiftUI

@MainActor
public struct ExhibitionEditorView: View {
    private let onSave: (ExhibitionCoverRecord) -> Void

    @State private var draft: ExhibitionCoverDraft

    public init(
        initialTitle: String = "",
        initialSeed: Int = 0,
        paletteVersion: PosterPaletteVersion = .current,
        onSave: @escaping (ExhibitionCoverRecord) -> Void
    ) {
        self.onSave = onSave
        _draft = State(initialValue: ExhibitionCoverDraft(
            title: initialTitle,
            seed: initialSeed,
            paletteVersion: paletteVersion
        ))
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                TextField("展覽名稱", text: $draft.title, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("exhibition-title-field")

                ExhibitionPosterCard(
                    title: previewTitle,
                    seed: draft.seed,
                    paletteVersion: draft.paletteVersion
                )
                .frame(maxWidth: 560)

                HStack(spacing: 12) {
                    Button("換一張", action: reroll)
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("reroll-exhibition-cover")
                    Button("定案儲存", action: save)
                        .buttonStyle(.borderedProminent)
                        .disabled(isTitleEmpty)
                        .accessibilityIdentifier("save-exhibition-cover")
                }

                Text("seed \(draft.seed) · \(draft.paletteVersion.rawValue)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("建立展覽")
    }

    private var isTitleEmpty: Bool {
        draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var previewTitle: String {
        isTitleEmpty ? "未命名展覽" : draft.title
    }

    private func reroll() {
        draft.reroll()
    }

    private func save() {
        guard !isTitleEmpty else { return }
        onSave(draft.makeRecord())
    }
}

#Preview("New exhibition editor") {
    NavigationStack {
        ExhibitionEditorView(initialTitle: "流動的邊界") { _ in }
    }
}
