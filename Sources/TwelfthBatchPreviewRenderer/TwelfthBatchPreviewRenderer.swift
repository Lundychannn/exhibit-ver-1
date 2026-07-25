import AppKit
import ExhibitionPosterLayout
import Foundation
import SwiftUI

@main
private struct TwelfthBatchPreviewRenderer {
    @MainActor
    static func main() throws {
        let output = URL(
            fileURLWithPath: CommandLine.arguments.dropFirst().first
                ?? "Artifacts/TwelfthBatchTypographyResearch",
            isDirectory: true
        )
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

        try ResearchFontRegistry.shared.registerAndValidate()
        ResearchTypographyAudit.validateGlyphCoverage()
        let glyphMetrics = ResearchTypographyAudit.glyphMetrics()
        let fontAudits = try ResearchTypographyAudit.assetAudits()
        let widthMeasurements = ResearchTypographyAudit.archivoWidthMeasurements()
        let members = ResearchEngineInventory.members()
        precondition(members.count == 20)

        let wallRenders: [(String, TypographyWall)] = [
            ("wall-30-current-color.png", TypographyWall(mode: .current, grayscale: false)),
            ("wall-30-current-grayscale.png", TypographyWall(mode: .current, grayscale: true)),
            ("wall-30-dual-instrument-color.png", TypographyWall(
                mode: .serif, serifCandidate: .instrument, strategy: .layoutFamily, grayscale: false
            )),
            ("wall-30-dual-instrument-grayscale.png", TypographyWall(
                mode: .serif, serifCandidate: .instrument, strategy: .layoutFamily, grayscale: true
            )),
            ("wall-30-dual-fraunces-color.png", TypographyWall(
                mode: .serif, serifCandidate: .fraunces, strategy: .layoutFamily, grayscale: false
            )),
            ("wall-30-dual-fraunces-grayscale.png", TypographyWall(
                mode: .serif, serifCandidate: .fraunces, strategy: .layoutFamily, grayscale: true
            )),
        ]
        for (name, view) in wallRenders {
            try render(view, to: output.appendingPathComponent(name), scale: 2)
            print("- `\(name)`")
        }

        try render(
            StrategyComparisonBoard(grayscale: false),
            to: output.appendingPathComponent("assignment-strategies-color.png"),
            scale: 2
        )
        try render(
            StrategyComparisonBoard(grayscale: true),
            to: output.appendingPathComponent("assignment-strategies-grayscale.png"),
            scale: 2
        )
        try render(
            FullMemberTypographyBoard(members: members),
            to: output.appendingPathComponent("full-engine-members.png"),
            scale: 2
        )
        try render(
            GlyphBoundsBoard(metrics: glyphMetrics),
            to: output.appendingPathComponent("glyph-bounds.png"),
            scale: 2
        )
        try render(
            ArchivoWidthAxisBoard(measurements: widthMeasurements),
            to: output.appendingPathComponent("archivo-width-axis.png"),
            scale: 2
        )
        try render(
            PairingSpecimenBoard(),
            to: output.appendingPathComponent("superfamily-pairing.png"),
            scale: 2
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(glyphMetrics).write(
            to: output.appendingPathComponent("glyph-bounds.json"),
            options: .atomic
        )
        try encoder.encode(fontAudits).write(
            to: output.appendingPathComponent("font-assets.json"),
            options: .atomic
        )
        try glyphCSV(glyphMetrics).write(
            to: output.appendingPathComponent("glyph-bounds.csv"),
            atomically: true,
            encoding: .utf8
        )
        try widthCSV(widthMeasurements).write(
            to: output.appendingPathComponent("archivo-width-axis.csv"),
            atomically: true,
            encoding: .utf8
        )
        try manifest(fontAudits: fontAudits).write(
            to: output.appendingPathComponent("manifest.md"),
            atomically: true,
            encoding: .utf8
        )
    }

    @MainActor
    private static func render<V: View>(_ view: V, to destination: URL, scale: CGFloat) throws {
        let renderer = ImageRenderer(content: view.fixedSize())
        renderer.scale = scale
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let representation = NSBitmapImageRep(data: tiff),
              let png = representation.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try png.write(to: destination, options: .atomic)
    }

    private static func glyphCSV(_ rows: [GlyphBoundsMetric]) -> String {
        let header = "script,channel,face,sample,advance_em,ink_top_em,ink_bottom_em,typo_ascent_em,typo_descent_em,overflow_top_em,overflow_bottom_em,overflow_leading_em,overflow_trailing_em,x_height_em"
        let body = rows.map { row in
            [
                row.script, row.channel, row.face, row.sample,
                decimal(row.advanceEm), decimal(row.inkTopEm), decimal(row.inkBottomEm),
                decimal(row.typographicAscentEm), decimal(row.typographicDescentEm),
                decimal(row.overflowTopEm), decimal(row.overflowBottomEm),
                decimal(row.overflowLeadingEm), decimal(row.overflowTrailingEm),
                decimal(row.xHeightEm),
            ].map(csvEscape).joined(separator: ",")
        }
        return ([header] + body).joined(separator: "\n") + "\n"
    }

    private static func widthCSV(_ rows: [(CGFloat, Double)]) -> String {
        "wdth,advance_pt\n" + rows.map {
            "\(Int($0.0)),\(decimal($0.1))"
        }.joined(separator: "\n") + "\n"
    }

    private static func manifest(fontAudits: [FontAssetAudit]) -> String {
        let bytes = fontAudits.reduce(0) { $0 + $1.bytes }
        return """
        # Twelfth-batch typography research renders

        Research-only output. No production font, frozen color, bilingual, responsive, or hanging constant was modified.

        - Three 30-card conditions, each in color and grayscale: frozen current, Instrument-serif pair, Fraunces-serif pair.
        - Assignment comparison: layout-family and wall-seeded fixed 60:40 cohort, both serif candidates.
        - Full 20-member engine inventory: 8 live title layouts plus 8 motifs and 4 patterns exposed through the archived v1 member path.
        - Glyph-path metrics for Thai and Arabic; Archivo width-axis specimen and advances.
        - Full-script superfamily specimen with locale-correct Source Han TW / JP / KR faces.
        - Bundled research font bytes: \(bytes).

        The two dual-channel walls use the layout-family proposal (F1 serif / F2 sans). F3 remains decoration metadata and does not override the title-layout authority. The strategy board separately exposes the low-granularity wall cohort proposal. A card never mixes axes.
        """ + "\n"
    }

    private static func decimal(_ number: Double) -> String {
        String(format: "%.5f", number)
    }

    private static func csvEscape(_ value: String) -> String {
        "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
    }
}
