import AppKit
import ExhibitionPosterLayout
import SwiftUI

private struct CoverFixture {
    let title: String
    let secondary: String?
    let language: PosterLanguage
}

private let fixtures: [CoverFixture] = [
    .init(title: "明日檔案", secondary: "ARCHIVE OF TOMORROW", language: .chineseEnglish),
    .init(title: "FORM AND MEMORY", secondary: nil, language: .english),
    .init(title: "光の余白", secondary: "THE SPACE OF LIGHT", language: .japaneseEnglish),
    .init(title: "MÉMOIRE DES FORMES", secondary: nil, language: .automatic),
    .init(title: "경계의 리듬", secondary: "RHYTHM OF BORDERS", language: .korean),
    .init(title: "CARTOGRAFÍAS ÍNTIMAS", secondary: nil, language: .spanish),
    .init(title: "ذاكرة المكان", secondary: "MEMORY OF PLACE", language: .arabic),
    .init(title: "เวลาและร่องรอย", secondary: "TIME AND TRACE", language: .thai),
    .init(title: "物與觀看", secondary: "OBJECTS AND SEEING", language: .chineseEnglish),
    .init(title: "BAUHAUS REVISITED", secondary: nil, language: .english),
    .init(title: "都市の断片", secondary: "FRAGMENTS OF THE CITY", language: .japaneseEnglish),
    .init(title: "SILENCE IN MOTION", secondary: nil, language: .english),
]

private let regressionCases: [CoverFixture] = [
    .init(title: "ذاكرة المكان", secondary: "MEMORY OF PLACE", language: .arabic),
    .init(title: "เวลาและร่องรอย", secondary: "TIME AND TRACE", language: .thai),
    .init(title: "明日檔案", secondary: "ARCHIVE OF TOMORROW", language: .chineseEnglish),
    .init(title: "光の余白", secondary: "THE SPACE OF LIGHT", language: .japaneseEnglish),
    .init(title: "경계의 리듬", secondary: "RHYTHM OF BORDERS", language: .korean),
]

private let wallCanvas = Color(
    red: 250.0 / 255.0,
    green: 249.0 / 255.0,
    blue: 245.0 / 255.0
)

private struct AcceptanceWall: View {
    let count: Int
    let seed: Int
    let grayscale: Bool
    let verticalOffsetMode: HangingWallEngine.DebugOptions.VerticalOffsetMode

    private let wallWidth = 348.0

    private var featured: Set<Int> {
        Set(stride(from: 0, to: count, by: 7))
    }

    private var items: [HangingWallItem<Int>] {
        (0..<count).map { index in
            HangingWallItem.generated(id: index, isFeatured: featured.contains(index))
        }
    }

    private var plan: HangingWallPlan<Int> {
        HangingWallEngine(
            debugOptions: .init(verticalOffsetMode: verticalOffsetMode)
        ).layout(items: items, wallSeed: seed, containerWidth: wallWidth)
    }

    var body: some View {
        let plan = plan
        VStack(alignment: .leading, spacing: 0) {
            header(plan: plan)
                .frame(width: wallWidth, height: 104, alignment: .topLeading)
            HangingWallSurface(plan: plan) { placement in
                let fixture = fixtures[placement.sourceIndex % fixtures.count]
                // No QA strings enter this production card call. Featured state and source index
                // exist only in the plan/header layer.
                ExhibitionPosterCover(
                    title: fixture.title,
                    secondaryTitle: fixture.secondary,
                    language: fixture.language,
                    seed: 20_260_700 + placement.sourceIndex,
                    paletteVersion: .v2,
                    aspectRatio: PosterAspectRatio(width: 3, height: 4),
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
            height: 22 + 104 + plan.bounds.height + 24,
            alignment: .topLeading
        )
        .background(wallCanvas)
    }

    @ViewBuilder
    private func header(plan: HangingWallPlan<Int>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("BATCH 9 · \(count) ITEMS · \(grayscale ? "GRAYSCALE" : "COLOR")")
                .font(.system(size: 13, weight: .bold, design: .rounded))
            Text("ROWS \(plan.rows.count)   FEATURED→LARGE \(plan.featuredInLargeSlotCount)   OFFSET \(Int(verticalOffsetMode.rawValue))PT")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
            Text("FEATURED SOURCE POSITIONS: \(featured.sorted().map { String($0 + 1) }.joined(separator: ", "))")
                .font(.system(size: 8.5, weight: .medium, design: .monospaced))
            Text(histogramLine(plan.templateHistogram()))
                .font(.system(size: 8.5, weight: .medium, design: .monospaced))
            Text("CARD = PRODUCTION COVER CALL · NO QA COPY · CANVAS #FAF9F5")
                .font(.system(size: 8, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(Color.black.opacity(0.82))
    }

    private func histogramLine(_ histogram: [HangingWallTemplateID: Int]) -> String {
        let labels: [(HangingWallTemplateID, String)] = [
            (.single, "S"), (.equalPair, "2="), (.largeSmall, "L/S"),
            (.smallLarge, "S/L"), (.triptych, "3"), (.largeStack, "L/ST"),
            (.stackLarge, "ST/L"), (.tailSingle, "TAIL"),
        ]
        return labels.map { "\($0.1):\(histogram[$0.0, default: 0])" }.joined(separator: "  ")
    }
}

private struct ThresholdDecisionBoard: View {
    private let samples: [(CGFloat, String)] = [
        (176, "≥168 · FULL"),
        (160, "<168 · NO METADATA"),
        (120, "≥112 · PRIMARY + SECONDARY"),
        (104, "<112 · PRIMARY ONLY"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            boardHeader(
                "WIDTH-TIER DECISION",
                "PROPOSAL T1 168PT · T2 112PT · WHOLE-ROLE UNLOADING"
            )
            HStack(alignment: .top, spacing: 24) {
                ForEach(Array(samples.enumerated()), id: \.offset) { index, sample in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(sample.1)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                        ExhibitionPosterCover(
                            title: "明日檔案",
                            secondaryTitle: "ARCHIVE OF TOMORROW",
                            eyebrow: "CONTEMPORARY ART",
                            footer: "TAIPEI · 2026",
                            language: .chineseEnglish,
                            seed: 907 + index,
                            paletteVersion: .v2,
                            aspectRatio: PosterAspectRatio(width: 3, height: 4),
                            layoutOverride: .bilingualCross
                        )
                        .frame(width: sample.0, height: sample.0 / 0.75)
                    }
                }
            }
        }
        .padding(30)
        .background(wallCanvas)
    }
}

private struct NarrowEdgeBandBoard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            boardHeader(
                "EDGE BAND · NARROW-SLOT GUARD",
                "TEXT MUST CLEAR TOP/BOTTOM CROP · METADATA/SECONDARY UNLOAD BY WIDTH"
            )
            HStack(alignment: .top, spacing: 28) {
                ForEach([CGFloat(140), 112, 80], id: \.self) { width in
                    VStack(spacing: 8) {
                        Text("W \(Int(width))PT")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                        ExhibitionPosterCover(
                            title: "RESONANCE",
                            eyebrow: "SOLO EXHIBITION",
                            footer: "LONDON · 2026",
                            language: .english,
                            seed: 31,
                            paletteVersion: .v2,
                            aspectRatio: PosterAspectRatio(width: 3, height: 4),
                            layoutOverride: .edgeBand
                        )
                        .frame(width: width, height: width / 0.75)
                    }
                }
            }
        }
        .padding(30)
        .background(wallCanvas)
    }
}

private struct SecondaryRecipeBoard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            boardHeader(
                "SECONDARY ROLE RECIPES",
                "ALL DIFFER FROM PRIMARY ON SIZE + WEIGHT + TRACKING · A IS CURRENT PROPOSAL"
            )
            HStack(alignment: .top, spacing: 24) {
                ForEach(Array(PosterSecondaryStyleRecipe.allCases.enumerated()), id: \.offset) { index, recipe in
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(["A", "B", "C"][index]) · \(recipe.rawValue)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                        ExhibitionPosterCover(
                            title: "明日檔案",
                            secondaryTitle: "ARCHIVE OF TOMORROW",
                            language: .chineseEnglish,
                            seed: 910,
                            paletteVersion: .v2,
                            aspectRatio: PosterAspectRatio(width: 3, height: 4),
                            layoutOverride: .bilingualCross,
                            secondaryStyleRecipe: recipe
                        )
                        .frame(width: 220, height: 220 / 0.75)
                    }
                }
            }
        }
        .padding(30)
        .background(wallCanvas)
    }
}

private struct RegressionBoard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            boardHeader(
                "BILINGUAL COLLISION REGRESSION",
                "LEFT = LEGACY GEOMETRY REPLICA · RIGHT = PRODUCTION FIX · AR/TH/ZH/JA/KO + EN"
            )
            ForEach(Array(regressionCases.enumerated()), id: \.offset) { index, fixture in
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(index + 1) · \(fixture.language.rawValue) · \(fixture.title) / \(fixture.secondary ?? "")")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                    HStack(spacing: 20) {
                        VStack(spacing: 6) {
                            Text("BEFORE")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                            LegacyBilingualReplica(fixture: fixture, seed: 1_100 + index)
                                .frame(width: 180, height: 240)
                                .clipped()
                        }
                        VStack(spacing: 6) {
                            Text("AFTER · ACTUAL COVER")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                            ExhibitionPosterCover(
                                title: fixture.title,
                                secondaryTitle: fixture.secondary,
                                language: fixture.language,
                                seed: 1_100 + index,
                                paletteVersion: .v2,
                                aspectRatio: PosterAspectRatio(width: 3, height: 4),
                                layoutOverride: .bilingualCross
                            )
                            .frame(width: 180, height: 240)
                        }
                    }
                }
            }
        }
        .padding(30)
        .background(wallCanvas)
    }
}

private struct LegacyBilingualReplica: View {
    let fixture: CoverFixture
    let seed: Int

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let unit = min(size.width, size.height)
            let palette = PosterPalette.mutedPalette(
                title: fixture.title,
                seed: seed,
                paletteVersion: .v2
            )
            let primaryChunks = PosterLayoutEngine.balancedChunks(
                fixture.title,
                count: 2,
                language: fixture.language
            )
            let secondaryChunks = PosterLayoutEngine.balancedChunks(
                fixture.secondary ?? "EXHIBITION",
                count: 3,
                language: .english
            )
            ZStack {
                palette.background
                VStack(alignment: .leading, spacing: -unit * 0.008) {
                    ForEach(Array(primaryChunks.enumerated()), id: \.offset) { _, chunk in
                        Text(chunk)
                            .font(.system(size: unit * 0.22, weight: .black))
                            .foregroundStyle(palette.titleColor)
                            .lineLimit(1)
                    }
                }
                .frame(width: size.width * 0.76, alignment: .leading)
                .position(x: size.width * 0.44, y: size.height * 0.52)
                VStack(alignment: .trailing, spacing: unit * 0.004) {
                    ForEach(Array(secondaryChunks.enumerated()), id: \.offset) { _, chunk in
                        Text(chunk.uppercased())
                            .font(.system(size: unit * 0.065, weight: .bold))
                            .tracking(unit * 0.005)
                            .foregroundStyle(palette.accent)
                            .lineLimit(1)
                    }
                }
                .frame(width: size.width * 0.88, alignment: .trailing)
                .offset(y: size.height * 0.2)
            }
        }
    }
}

@ViewBuilder
private func boardHeader(_ title: String, _ detail: String) -> some View {
    VStack(alignment: .leading, spacing: 6) {
        Text(title)
            .font(.system(size: 18, weight: .bold, design: .rounded))
        Text(detail)
            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
            .foregroundStyle(.secondary)
    }
}

@main
private struct NinthBatchPreviewRenderer {
    @MainActor
    static func main() throws {
        let output = URL(
            fileURLWithPath: CommandLine.arguments.dropFirst().first
                ?? "Artifacts/NinthBatchAcceptance",
            isDirectory: true
        )
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        var manifest: [String] = [
            "# Ninth-batch acceptance artifacts",
            "",
            "Wall cards call `ExhibitionPosterCover` without QA eyebrow/footer/numbering. Featured source positions exist only in wall headers.",
            "",
        ]
        let seeds = [14: 81_414, 30: 83_030, 50: 85_050]
        for count in [14, 30, 50] {
            for grayscale in [false, true] {
                let mode = grayscale ? "grayscale" : "color"
                let filename = "batch9-hanging-\(count)-\(mode).png"
                try render(
                    AcceptanceWall(
                        count: count,
                        seed: seeds[count]!,
                        grayscale: grayscale,
                        verticalOffsetMode: .approvedFivePoints
                    ),
                    to: output.appendingPathComponent(filename)
                )
                manifest.append("- `\(filename)`")
            }
        }

        try render(
            ThresholdDecisionBoard(),
            to: output.appendingPathComponent("threshold-tier-comparison.png")
        )
        manifest.append("- `threshold-tier-comparison.png`")
        try render(
            NarrowEdgeBandBoard(),
            to: output.appendingPathComponent("edge-band-narrow-slot.png")
        )
        manifest.append("- `edge-band-narrow-slot.png`")
        try render(
            SecondaryRecipeBoard(),
            to: output.appendingPathComponent("secondary-style-recipes.png")
        )
        manifest.append("- `secondary-style-recipes.png`")
        try render(
            RegressionBoard(),
            to: output.appendingPathComponent("bilingual-regression-before-after.png")
        )
        manifest.append("- `bilingual-regression-before-after.png`")

        for offset in [
            HangingWallEngine.DebugOptions.VerticalOffsetMode.zeroForDeviceReview,
            .approvedFivePoints,
        ] {
            let filename = "device-review-offset-\(Int(offset.rawValue))pt.png"
            try render(
                AcceptanceWall(
                    count: 30,
                    seed: seeds[30]!,
                    grayscale: false,
                    verticalOffsetMode: offset
                ),
                to: output.appendingPathComponent(filename)
            )
            manifest.append("- `\(filename)`")
        }

        let manifestURL = output.appendingPathComponent("manifest.md")
        try (manifest.joined(separator: "\n") + "\n")
            .write(to: manifestURL, atomically: true, encoding: .utf8)
        for line in manifest.dropFirst(4) { print(line) }
        print(manifestURL.path)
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
