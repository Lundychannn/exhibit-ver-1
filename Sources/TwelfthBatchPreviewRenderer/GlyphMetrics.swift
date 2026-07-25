import CoreText
import ExhibitionPosterLayout
import Foundation
import SwiftUI

struct GlyphBoundsMetric: Codable, Identifiable, Sendable {
    let id: String
    let script: String
    let channel: String
    let face: String
    let sample: String
    let em: Double
    let advanceEm: Double
    let inkTopEm: Double
    let inkBottomEm: Double
    let typographicAscentEm: Double
    let typographicDescentEm: Double
    let overflowTopEm: Double
    let overflowBottomEm: Double
    let overflowLeadingEm: Double
    let overflowTrailingEm: Double
    let xHeightEm: Double
}

struct FontAssetAudit: Codable, Identifiable, Sendable {
    let id: String
    let fileName: String
    let postScriptName: String
    let bytes: Int
    let weightCoverage: String
    let axisTags: [String]
    let license: String
}

@MainActor
enum ResearchTypographyAudit {
    static let thaiStress = "กิ๊ กื๋ ป่ำ ฤๅ"
    static let arabicStress = "ذاكرة يحيى عميق"

    static func glyphMetrics() -> [GlyphBoundsMetric] {
        let size: CGFloat = 100
        let records: [(ResearchScript, String, String, CTFont)] = [
            (.thai, "CURRENT", "System Thai Bold", systemFont(size: size, language: "th")),
            (.thai, "SANS", ResearchFontPairing.notoSansThai.postScriptName,
             ResearchFontRegistry.shared.coreTextFont(face: ResearchFontPairing.notoSansThai, size: size)),
            (.thai, "SERIF", ResearchFontPairing.notoSerifThai.postScriptName,
             ResearchFontRegistry.shared.coreTextFont(face: ResearchFontPairing.notoSerifThai, size: size)),
            (.arabic, "CURRENT", "System Arabic Bold", systemFont(size: size, language: "ar")),
            (.arabic, "SANS", ResearchFontPairing.notoSansArabic.postScriptName,
             ResearchFontRegistry.shared.coreTextFont(face: ResearchFontPairing.notoSansArabic, size: size)),
            (.arabic, "SERIF", ResearchFontPairing.notoNaskhArabic.postScriptName,
             ResearchFontRegistry.shared.coreTextFont(face: ResearchFontPairing.notoNaskhArabic, size: size)),
        ]
        return records.map { script, channel, face, font in
            measure(
                script: script,
                channel: channel,
                face: face,
                sample: script == .thai ? thaiStress : arabicStress,
                font: font
            )
        }
    }

    static func assetAudits() throws -> [FontAssetAudit] {
        try ResearchFontPairing.allAssets.map { face in
            let url = try ResearchFontRegistry.shared.fontFileURL(face)
            let values = try url.resourceValues(forKeys: [.fileSizeKey])
            let font = ResearchFontRegistry.shared.coreTextFont(face: face, size: 100)
            return FontAssetAudit(
                id: face.assetName,
                fileName: face.fileName,
                postScriptName: face.postScriptName,
                bytes: values.fileSize ?? 0,
                weightCoverage: face.weightCoverage,
                axisTags: variationAxes(font),
                license: "SIL OFL 1.1"
            )
        }
    }

    static func archivoWidthMeasurements() -> [(CGFloat, Double)] {
        [62, 82, 100, 125].map { width in
            let font = ResearchFontRegistry.shared.coreTextFont(
                face: ResearchFontPairing.archivo,
                size: 64,
                overridingVariations: ["wght": 700, "wdth": width]
            )
            return (width, lineAdvance("VARIABLE WIDTH", font: font))
        }
    }

    static func validateGlyphCoverage() {
        let samples: [(ResearchFontFace, String)] = [
            (ResearchFontPairing.archivo, "MEMORY OF PLACE"),
            (ResearchFontPairing.instrument, "MEMORY OF PLACE"),
            (ResearchFontPairing.fraunces, "MEMORY OF PLACE"),
            (ResearchFontPairing.sourceHanSans, "明日档案"),
            (ResearchFontPairing.sourceHanSansTraditionalChinese, "明日檔案"),
            (ResearchFontPairing.sourceHanSansJapanese, "光の余白"),
            (ResearchFontPairing.sourceHanSansKorean, "경계의 리듬"),
            (ResearchFontPairing.sourceHanSerif, "明日檔案"),
            (ResearchFontPairing.sourceHanSerifJapanese, "光の余白"),
            (ResearchFontPairing.sourceHanSerifKorean, "경계의 리듬"),
            (ResearchFontPairing.notoSansArabic, arabicStress),
            (ResearchFontPairing.notoNaskhArabic, arabicStress),
            (ResearchFontPairing.notoSansThai, thaiStress),
            (ResearchFontPairing.notoSerifThai, thaiStress),
        ]
        for (face, sample) in samples {
            let font = ResearchFontRegistry.shared.coreTextFont(face: face, size: 64)
            precondition(hasGlyphs(for: sample, font: font), "Missing glyph in \(face.postScriptName): \(sample)")
        }
        let archivoAxes = Set(variationAxes(
            ResearchFontRegistry.shared.coreTextFont(face: ResearchFontPairing.archivo, size: 64)
        ))
        precondition(archivoAxes.contains("wght") && archivoAxes.contains("wdth"))
    }

    private static func measure(
        script: ResearchScript,
        channel: String,
        face: String,
        sample: String,
        font: CTFont
    ) -> GlyphBoundsMetric {
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(rawValue: kCTFontAttributeName as String): font,
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: sample, attributes: attributes))
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let advance = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        let ink = CTLineGetBoundsWithOptions(line, [.useGlyphPathBounds, .excludeTypographicLeading])
        let em = max(1, CTFontGetSize(font))
        let topOverflow = max(0, ink.maxY - ascent)
        let bottomOverflow = max(0, -descent - ink.minY)
        let leadingOverflow = max(0, -ink.minX)
        let trailingOverflow = max(0, ink.maxX - advance)
        return GlyphBoundsMetric(
            id: "\(script.rawValue)-\(channel.lowercased())",
            script: script.rawValue,
            channel: channel,
            face: face,
            sample: sample,
            em: Double(em),
            advanceEm: Double(advance / em),
            inkTopEm: Double(ink.maxY / em),
            inkBottomEm: Double(-ink.minY / em),
            typographicAscentEm: Double(ascent / em),
            typographicDescentEm: Double(descent / em),
            overflowTopEm: Double(topOverflow / em),
            overflowBottomEm: Double(bottomOverflow / em),
            overflowLeadingEm: Double(leadingOverflow / em),
            overflowTrailingEm: Double(trailingOverflow / em),
            xHeightEm: Double(CTFontGetXHeight(font) / em)
        )
    }

    private static func systemFont(size: CGFloat, language: String) -> CTFont {
        let base = CTFontCreateUIFontForLanguage(.system, size, language as CFString)
            ?? CTFontCreateWithName("Helvetica" as CFString, size, nil)
        return CTFontCreateCopyWithSymbolicTraits(base, size, nil, .boldTrait, .boldTrait) ?? base
    }

    private static func hasGlyphs(for string: String, font: CTFont) -> Bool {
        let visible = string.filter { !$0.isWhitespace }
        let units = Array(visible.utf16)
        var glyphs = Array(repeating: CGGlyph(), count: units.count)
        return units.withUnsafeBufferPointer { characters in
            glyphs.withUnsafeMutableBufferPointer { output in
                CTFontGetGlyphsForCharacters(font, characters.baseAddress!, output.baseAddress!, units.count)
            }
        }
    }

    private static func lineAdvance(_ string: String, font: CTFont) -> Double {
        let line = CTLineCreateWithAttributedString(NSAttributedString(
            string: string,
            attributes: [NSAttributedString.Key(rawValue: kCTFontAttributeName as String): font]
        ))
        return CTLineGetTypographicBounds(line, nil, nil, nil)
    }

    private static func variationAxes(_ font: CTFont) -> [String] {
        guard let axes = CTFontCopyVariationAxes(font) as? [[CFString: Any]] else { return [] }
        return axes.compactMap { axis in
            guard let number = axis[kCTFontVariationAxisIdentifierKey] as? NSNumber else { return nil }
            return tagString(number.uint32Value)
        }
    }

    private static func tagString(_ tag: UInt32) -> String {
        String(bytes: [
            UInt8((tag >> 24) & 0xff), UInt8((tag >> 16) & 0xff),
            UInt8((tag >> 8) & 0xff), UInt8(tag & 0xff),
        ], encoding: .ascii) ?? String(tag)
    }
}

struct GlyphBoundsBoard: View {
    let metrics: [GlyphBoundsMetric]
    private let sampleSize: CGFloat = 42

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            researchBoardHeader(
                "BATCH 12 · GLYPH BOUNDS",
                "ACTUAL GLYPH-PATH BOUNDS / TYPOGRAPHIC BOX · 100PT MEASUREMENT"
            )
            ForEach(metrics) { metric in
                HStack(alignment: .center, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(metric.script.uppercased()) · \(metric.channel)")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                        Text(metric.face).font(.system(size: 10, weight: .semibold))
                        Text(String(format: "ink +%.3f / −%.3f em", metric.inkTopEm, metric.inkBottomEm))
                            .font(.system(size: 8, design: .monospaced))
                        Text(String(format: "outside typo top %.3f · bottom %.3f em", metric.overflowTopEm, metric.overflowBottomEm))
                            .font(.system(size: 8, design: .monospaced))
                    }
                    .frame(width: 270, alignment: .leading)
                    sample(metric)
                        .frame(width: 500, height: 94)
                        .overlay(Rectangle().stroke(Color.black.opacity(0.18), lineWidth: 1))
                }
            }
            Text("Production comparison pads: Thai top 0.22 / bottom 0.08 / side 0.05 em; Arabic top 0.08 / bottom 0.20 / side 0.06 em.")
                .font(.system(size: 9, weight: .medium, design: .monospaced))
        }
        .padding(28)
        .background(researchCanvas)
    }

    private func sample(_ metric: GlyphBoundsMetric) -> some View {
        let face: ResearchFontFace?
        switch metric.id {
        case "thai-sans": face = ResearchFontPairing.notoSansThai
        case "thai-serif": face = ResearchFontPairing.notoSerifThai
        case "arabic-sans": face = ResearchFontPairing.notoSansArabic
        case "arabic-serif": face = ResearchFontPairing.notoNaskhArabic
        default: face = nil
        }
        let font: Font = if let face {
            Font(ResearchFontRegistry.shared.coreTextFont(face: face, size: sampleSize))
        } else {
            .system(size: sampleSize, weight: .bold)
        }
        return ZStack {
            Rectangle().fill(Color.blue.opacity(0.05)).frame(height: sampleSize)
            Text(metric.sample)
                .font(font)
                .foregroundStyle(Color.black.opacity(0.84))
                .fixedSize()
        }
    }
}

struct ArchivoWidthAxisBoard: View {
    let measurements: [(CGFloat, Double)]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            researchBoardHeader(
                "BATCH 12 · ARCHIVO WIDTH AXIS",
                "SAME 64PT / WGHT 700 · WDTH 62 / 82 / 100 / 125"
            )
            ForEach(Array(measurements.enumerated()), id: \.offset) { _, measurement in
                let font = ResearchFontRegistry.shared.coreTextFont(
                    face: ResearchFontPairing.archivo,
                    size: 64,
                    overridingVariations: ["wght": 700, "wdth": measurement.0]
                )
                HStack(spacing: 20) {
                    Text("WDTH \(Int(measurement.0))\n\(Int(measurement.1.rounded())) PT")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .frame(width: 90, alignment: .leading)
                    Text("VARIABLE WIDTH")
                        .font(Font(font))
                        .lineLimit(1)
                        .fixedSize()
                }
            }
        }
        .padding(28)
        .background(researchCanvas)
    }
}

struct PairingSpecimenBoard: View {
    private struct Row: Identifiable {
        let id: String
        let sample: String
        let script: ResearchScript
    }

    private let rows: [Row] = [
        .init(id: "LATIN", sample: "ARCHIVE OF TOMORROW", script: .latin),
        .init(id: "ZH-HANT", sample: "明日檔案", script: .cjk),
        .init(id: "JA", sample: "光の余白", script: .japanese),
        .init(id: "KO", sample: "경계의 리듬", script: .korean),
        .init(id: "AR", sample: "ذاكرة المكان", script: .arabic),
        .init(id: "TH", sample: "เวลาและร่องรอย", script: .thai),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            researchBoardHeader(
                "BATCH 12 · SUPERFAMILY PAIRING SPECIMEN",
                "CURRENT / SANS / SERIF I / SERIF II · EACH CELL USES ONE AXIS"
            )
            HStack(spacing: 14) {
                Text("SCRIPT").frame(width: 88, alignment: .leading)
                Text("CURRENT")
                Text("SANS")
                Text("SERIF I")
                Text("SERIF II")
            }
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            ForEach(rows) { row in
                HStack(spacing: 14) {
                    Text(row.id)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .frame(width: 88, alignment: .leading)
                    specimen(row, axis: .current, candidate: .instrument)
                    specimen(row, axis: .sans, candidate: .instrument)
                    specimen(row, axis: .serif, candidate: .instrument)
                    specimen(row, axis: .serif, candidate: .fraunces)
                }
            }
        }
        .padding(28)
        .background(researchCanvas)
    }

    private func specimen(
        _ row: Row,
        axis: ResearchVoiceAxis,
        candidate: ResearchSerifCandidate
    ) -> some View {
        Text(row.sample)
            .font(ResearchFontRegistry.shared.swiftUIFont(
                axis: axis,
                serif: candidate,
                script: row.script,
                size: row.script == .latin ? 25 : 30
            ))
            .lineLimit(2)
            .minimumScaleFactor(0.65)
            .frame(width: 205, height: 100)
            .background(Color.black.opacity(0.035))
            .overlay(Rectangle().stroke(Color.black.opacity(0.12), lineWidth: 1))
    }
}
