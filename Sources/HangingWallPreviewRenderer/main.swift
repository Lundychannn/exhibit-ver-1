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
    .init(title: "光の余白", secondary: "THE SPACE OF LIGHT", language: .japanese),
    .init(title: "MÉMOIRE DES FORMES", secondary: nil, language: .automatic),
    .init(title: "경계의 리듬", secondary: "RHYTHM OF BORDERS", language: .korean),
    .init(title: "CARTOGRAFÍAS ÍNTIMAS", secondary: nil, language: .spanish),
    .init(title: "ذاكرة المكان", secondary: "MEMORY OF PLACE", language: .arabic),
    .init(title: "เวลาและร่องรอย", secondary: "TIME AND TRACE", language: .thai),
    .init(title: "物與觀看", secondary: "OBJECTS AND SEEING", language: .chineseEnglish),
    .init(title: "BAUHAUS REVISITED", secondary: nil, language: .english),
    .init(title: "都市の断片", secondary: nil, language: .japanese),
    .init(title: "SILENCE IN MOTION", secondary: nil, language: .english),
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

    private let wallWidth = 348.0
    private let horizontalPadding = 24.0
    private let topPadding = 22.0
    private let headerHeight = 92.0

    private var featured: Set<Int> {
        guard count > 3 else { return [] }
        return Set(stride(from: 0, to: count, by: 7))
    }

    private var items: [HangingWallItem<Int>] {
        (0..<count).map { index in
            HangingWallItem.generated(
                id: index,
                isFeatured: featured.contains(index)
            )
        }
    }

    private var plan: HangingWallPlan<Int> {
        HangingWallEngine().layout(
            items: items,
            wallSeed: seed,
            containerWidth: wallWidth
        )
    }

    var body: some View {
        let plan = plan
        VStack(alignment: .leading, spacing: 0) {
            header(plan: plan)
                .frame(width: wallWidth, height: headerHeight, alignment: .topLeading)
            HangingWallSurface(plan: plan) { placement in
                let fixture = fixtures[placement.sourceIndex % fixtures.count]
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
        .padding(.horizontal, horizontalPadding)
        .padding(.top, topPadding)
        .padding(.bottom, 24)
        .frame(
            width: wallWidth + horizontalPadding * 2,
            height: topPadding + headerHeight + plan.bounds.height + 24,
            alignment: .topLeading
        )
        .background(wallCanvas)
    }

    @ViewBuilder
    private func header(plan: HangingWallPlan<Int>) -> some View {
        let histogram = plan.templateHistogram()
        VStack(alignment: .leading, spacing: 5) {
            Text("SWIFT HANGING WALL · \(count) ITEMS · \(grayscale ? "GRAYSCALE" : "COLOR")")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .tracking(0.6)
            Text("ROWS \(plan.rows.count)   FEATURED→LARGE \(plan.featuredInLargeSlotCount)   SEED \(seed)")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
            Text(histogramLine(histogram))
                .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text("CENTERLINE · J ±17.5% · CARD OFFSET ±5PT · CANVAS #FAF9F5")
                .font(.system(size: 8, weight: .regular, design: .monospaced))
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
        return labels
            .map { "\($0.1):\(histogram[$0.0, default: 0])" }
            .joined(separator: "  ")
    }
}

@main
private struct HangingWallPreviewRenderer {
    @MainActor
    static func main() throws {
        let output = URL(
            fileURLWithPath: CommandLine.arguments.dropFirst().first
                ?? "Artifacts/EighthBatchHangingSwift",
            isDirectory: true
        )
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

        let seeds = [1: 80_801, 2: 80_802, 3: 80_803, 14: 81_414, 30: 83_030, 50: 85_050]
        var manifest: [String] = [
            "# Eighth-batch Swift hanging-wall acceptance renders",
            "",
            "All cards are rendered by `ExhibitionPosterCover` with palette v2. The wall canvas remains `#FAF9F5`; grayscale applies to cover content only.",
            "",
            "| Items | Mode | Seed | Rows | Featured→large | Histogram | File |",
            "|---:|---|---:|---:|---:|---|---|",
        ]

        for count in [1, 2, 3, 14, 30, 50] {
            let seed = seeds[count]!
            for grayscale in [false, true] {
                let mode = grayscale ? "grayscale" : "color"
                let filename = "swift-hanging-\(count)-\(mode).png"
                let destination = output.appendingPathComponent(filename)
                try render(AcceptanceWall(count: count, seed: seed, grayscale: grayscale), to: destination)

                let featured = count > 3 ? Set(stride(from: 0, to: count, by: 7)) : []
                let source = (0..<count).map { index in
                    HangingWallItem.generated(
                        id: index,
                        isFeatured: featured.contains(index)
                    )
                }
                let plan = HangingWallEngine().layout(
                    items: source,
                    wallSeed: seed,
                    containerWidth: 348
                )
                let histogram = plan.templateHistogram()
                    .sorted { $0.key.rawValue < $1.key.rawValue }
                    .map { "\($0.key.rawValue):\($0.value)" }
                    .joined(separator: ", ")
                manifest.append(
                    "| \(count) | \(mode) | \(seed) | \(plan.rows.count) | \(plan.featuredInLargeSlotCount) | \(histogram) | `\(filename)` |"
                )
                print(destination.path)
            }
        }
        let manifestURL = output.appendingPathComponent("manifest.md")
        try (manifest.joined(separator: "\n") + "\n")
            .write(to: manifestURL, atomically: true, encoding: .utf8)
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
