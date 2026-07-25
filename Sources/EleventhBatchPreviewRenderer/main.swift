import AppKit
import ExhibitionPosterLayout
import SwiftUI

private let wallCanvas = Color(
    red: 250.0 / 255.0,
    green: 249.0 / 255.0,
    blue: 245.0 / 255.0
)

private struct RegressionFixture: Sendable {
    let title: String
    let secondary: String
    let language: PosterLanguage
}

private let fixtures: [RegressionFixture] = [
    .init(title: "ذاكرة المكان", secondary: "MEMORY OF PLACE", language: .arabic),
    .init(title: "เวลาและร่องรอย", secondary: "TIME AND TRACE", language: .thai),
    .init(title: "明日檔案", secondary: "ARCHIVE OF TOMORROW", language: .chineseEnglish),
    .init(title: "光の余白", secondary: "THE SPACE OF LIGHT", language: .japaneseEnglish),
    .init(title: "경계의 리듬", secondary: "RHYTHM OF BORDERS", language: .korean),
]

private struct FrozenFiftyWall: View {
    let grayscale: Bool

    private let count = 50
    private let wallSeed = 115_050
    private let wallWidth: CGFloat = 348
    private let headerHeight: CGFloat = 142

    private var featured: Set<Int> {
        Set(stride(from: 0, to: count, by: 7))
    }

    private var items: [HangingWallItem<Int>] {
        (0..<count).map { index in
            HangingWallItem.generated(id: index, isFeatured: featured.contains(index))
        }
    }

    private var plan: HangingWallPlan<Int> {
        HangingWallEngine().layout(
            items: items,
            wallSeed: wallSeed,
            containerWidth: wallWidth
        )
    }

    var body: some View {
        let plan = plan
        VStack(alignment: .leading, spacing: 0) {
            header(plan: plan)
                .frame(width: wallWidth, height: headerHeight, alignment: .topLeading)
            HangingWallSurface(plan: plan) { placement in
                let layout = layout(for: placement.sourceIndex)
                let fixture = fixture(for: layout, index: placement.sourceIndex)
                // Acceptance labels remain outside this production cover call.
                ExhibitionPosterCover(
                    title: fixture.title,
                    secondaryTitle: fixture.secondary,
                    language: fixture.language,
                    seed: coverSeed(for: placement.sourceIndex),
                    paletteVersion: .v2,
                    aspectRatio: PosterAspectRatio(width: 3, height: 4),
                    layoutOverride: layout,
                    visibleViewportAspectRatio: placement.width / placement.height
                )
                .grayscale(grayscale ? 1 : 0)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 22)
        .padding(.bottom, 24)
        .frame(
            width: wallWidth + 48,
            height: 22 + headerHeight + plan.bounds.height + 24,
            alignment: .topLeading
        )
        .background(wallCanvas)
    }

    private func header(plan: HangingWallPlan<Int>) -> some View {
        let anchorSummary = secondaryAnchorHistogram(plan: plan)
        return VStack(alignment: .leading, spacing: 5) {
            Text("BATCH 11 · FROZEN 50 · \(grayscale ? "GRAYSCALE" : "COLOR")")
                .font(.system(size: 13, weight: .bold, design: .rounded))
            Text("ROWS \(plan.rows.count)   FEATURED→LARGE \(plan.featuredInLargeSlotCount)   SEED \(wallSeed)")
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
            Text(templateHistogramLine(plan.templateHistogram()))
                .font(.system(size: 8.2, weight: .medium, design: .monospaced))
            Text("SECONDARY ANCHORS · \(anchorSummary.line)")
                .font(.system(size: 8.2, weight: .medium, design: .monospaced))
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            Text("VISIBLE \(anchorSummary.visible) · UNLOADED \(anchorSummary.unloaded) · CORE-SEEDED SAFE SET")
                .font(.system(size: 8.2, weight: .semibold, design: .monospaced))
            Text("F1→C · F2→A · F3→B · T1 168 · T2 112 · CLEARANCE 0.75× · OFFSET 5PT")
                .font(.system(size: 7.8, design: .monospaced))
            Text("CARD = FROZEN PRODUCTION COVER · CANVAS #FAF9F5 · NO QA COPY")
                .font(.system(size: 7.8, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(Color.black.opacity(0.82))
    }

    private func secondaryAnchorHistogram(
        plan: HangingWallPlan<Int>
    ) -> (line: String, visible: Int, unloaded: Int) {
        var histogram: [PosterSecondaryAnchor: Int] = [:]
        var unloaded = 0
        for placement in plan.placements {
            if let anchor = secondaryAnchor(for: placement) {
                histogram[anchor, default: 0] += 1
            } else {
                unloaded += 1
            }
        }
        let line = PosterSecondaryAnchor.allCases.compactMap { anchor -> String? in
            guard let value = histogram[anchor], value > 0 else { return nil }
            return "\(anchorLabel(anchor)):\(value)"
        }.joined(separator: "  ")
        return (line, histogram.values.reduce(0, +), unloaded)
    }

    private func secondaryAnchor(
        for placement: HangingWallPlacement<Int>
    ) -> PosterSecondaryAnchor? {
        let layout = layout(for: placement.sourceIndex)
        let fixture = fixture(for: layout, index: placement.sourceIndex)
        let seed = coverSeed(for: placement.sourceIndex)
        let size = CGSize(width: placement.width, height: placement.height)
        let visibility = PosterCoverResponsivePolicy.visibility(renderWidth: placement.width)
        let recipe = PosterTranslationVoiceAssignment.recipe(for: layout)
        let source = PosterLayoutEngine().plan(
            title: fixture.title,
            secondaryTitle: fixture.secondary,
            language: fixture.language,
            seed: seed,
            paletteVersion: .v2,
            layoutOverride: layout
        )
        if layout == .bilingualCross {
            return PosterBilingualLayoutPlanner.plan(
                title: fixture.title,
                secondaryTitle: fixture.secondary,
                language: source.language,
                lineCount: source.lineCount,
                variation: source.variation,
                size: size,
                visibility: visibility,
                recipe: recipe,
                seed: seed
            ).secondaryAnchor
        }
        return PosterSecondaryLayoutPlanner.plan(
            secondaryTitle: fixture.secondary,
            layout: layout,
            variation: source.variation,
            size: size,
            visibility: visibility,
            recipe: recipe,
            seed: seed
        ).anchor
    }

    private func layout(for index: Int) -> PosterTitleLayout {
        PosterTitleLayout.allCases[index % PosterTitleLayout.allCases.count]
    }

    private func fixture(for layout: PosterTitleLayout, index: Int) -> RegressionFixture {
        switch layout {
        case .verticalColumns, .edgeBand:
            return fixtures[3]
        case .rightToLeftBlock:
            return fixtures[0]
        default:
            return fixtures[index % fixtures.count]
        }
    }

    private func coverSeed(for index: Int) -> Int { 110_000 + index }

    private func anchorLabel(_ anchor: PosterSecondaryAnchor) -> String {
        switch anchor {
        case .topLeading: "TL"
        case .topTrailing: "TR"
        case .bottomLeading: "BL"
        case .bottomTrailing: "BR"
        case .leadingTop: "LT"
        case .leadingCenter: "LC"
        case .leadingBottom: "LB"
        case .trailingTop: "RT"
        case .trailingCenter: "RC"
        case .trailingBottom: "RB"
        }
    }

    private func templateHistogramLine(_ histogram: [HangingWallTemplateID: Int]) -> String {
        let labels: [(HangingWallTemplateID, String)] = [
            (.single, "S"), (.equalPair, "2="), (.largeSmall, "L/S"),
            (.smallLarge, "S/L"), (.triptych, "3"), (.largeStack, "L/ST"),
            (.stackLarge, "ST/L"), (.tailSingle, "TAIL"),
        ]
        return labels.map { "\($0.1):\(histogram[$0.0, default: 0])" }.joined(separator: "  ")
    }
}

@main
private struct EleventhBatchPreviewRenderer {
    @MainActor
    static func main() throws {
        let output = URL(
            fileURLWithPath: CommandLine.arguments.dropFirst().first
                ?? "Artifacts/EleventhBatchFrozen",
            isDirectory: true
        )
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let renders: [(String, FrozenFiftyWall)] = [
            ("wall-50-frozen-color.png", FrozenFiftyWall(grayscale: false)),
            ("wall-50-frozen-grayscale.png", FrozenFiftyWall(grayscale: true)),
        ]
        for (name, view) in renders {
            try render(view, to: output.appendingPathComponent(name))
            print("- `\(name)`")
        }
        let manifest = """
        # Eleventh-batch frozen acceptance renders

        - `wall-50-frozen-color.png`
        - `wall-50-frozen-grayscale.png`

        Both walls use the frozen production `ExhibitionPosterCover` and `HangingWallEngine`.
        Header monitoring is derived from the core planners and reports the seeded safe-anchor histogram; no acceptance copy is injected into card content.
        Frozen inputs: F1→C, F2→A, F3→B; T1 168pt; T2 112pt; 0.75× secondary x-height clearance; 0.82 fallback scale; production vertical offset 5pt; canvas #FAF9F5.
        """ + "\n"
        try manifest.write(
            to: output.appendingPathComponent("manifest.md"),
            atomically: true,
            encoding: .utf8
        )
    }

    @MainActor
    private static func render<V: View>(_ view: V, to destination: URL) throws {
        let renderer = ImageRenderer(content: view.fixedSize())
        renderer.scale = 2
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let representation = NSBitmapImageRep(data: tiff),
              let png = representation.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try png.write(to: destination, options: .atomic)
    }
}
