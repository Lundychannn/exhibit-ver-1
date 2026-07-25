import AppKit
import SwiftUI
import XCTest
@testable import ExhibitionPosterLayout

@MainActor
final class PosterSnapshotTests: XCTestCase {
    private let fourByThreeFixtures: [(String, String, PosterLanguage, PosterTitleLayout)] = [
        ("4x3-monumental", "迴響", .chinese, .monumental),
        ("4x3-stacked", "記憶の輪郭", .japanese, .stacked),
        ("4x3-vertical", "「時間」12", .japanese, .verticalColumns),
        ("4x3-split-grid", "기억 시간 흐르는 형태", .korean, .splitGrid),
        ("4x3-edge-band", "RESONANCE", .english, .edgeBand),
        ("4x3-bilingual", "未來 Future 記憶 Memory", .chineseEnglish, .bilingualCross),
        ("4x3-rtl", "أصداء المكان", .arabic, .rightToLeftBlock),
        ("4x3-dense", "The Shape of Time and Other Possible Futures", .english, .denseEditorial),
    ]

    func testArabicCenteredAndRightAlignedVariants() throws {
        try assertSnapshot(
            cover(
                title: "أصداء المكان",
                language: .arabic,
                layout: .rightToLeftBlock,
                alignment: .center,
                aspectRatio: .portraitTwoToThree
            ),
            named: "arabic-centered",
            size: CGSize(width: 240, height: 360)
        )
        try assertSnapshot(
            cover(
                title: "أصداء المكان",
                language: .arabic,
                layout: .rightToLeftBlock,
                alignment: .trailing,
                aspectRatio: .portraitTwoToThree
            ),
            named: "arabic-right-aligned",
            size: CGSize(width: 240, height: 360)
        )
    }

    func testEveryLayoutAtFourByThree() throws {
        for (name, title, language, layout) in fourByThreeFixtures {
            try assertSnapshot(
                cover(
                    title: title,
                    language: language,
                    layout: layout,
                    alignment: language == .arabic ? .trailing : nil,
                    aspectRatio: .landscapeFourToThree
                ),
                named: name,
                size: CGSize(width: 400, height: 300)
            )
        }
    }

    func testRepeatedRenderIsPixelDeterministic() throws {
        let view = cover(
            title: "未來 Future 記憶 Memory",
            language: .chineseEnglish,
            layout: .bilingualCross,
            alignment: nil,
            aspectRatio: .landscapeFourToThree
        )
        let size = CGSize(width: 400, height: 300)
        XCTAssertEqual(try renderPNG(view, size: size), try renderPNG(view, size: size))
    }

    func testSplitGridCJKDoesNotWrapInsideTokenizerToken() throws {
        try assertSnapshot(
            cover(
                title: "循環城市未完成明日檔案",
                language: .chinese,
                layout: .splitGrid,
                alignment: .leading,
                aspectRatio: .landscapeFourToThree
            ),
            named: "4x3-split-grid-cjk-token-boundaries",
            size: CGSize(width: 400, height: 300)
        )
    }

    func testV2DeepAndLightEdgeBandSwitchInkDirection() throws {
        let deepPalette = PosterPalette.paletteForConvergenceTest(
            background: PosterOKLCH(lightness: 0.52, chroma: 0.075, hueDegrees: 246.6),
            requestedTitle: PosterOKLCH(lightness: 0.72, chroma: 0.012, hueDegrees: 246.6),
            inkMode: .light
        )
        let lightPalette = PosterPalette.paletteForConvergenceTest(
            background: PosterOKLCH(lightness: 0.79, chroma: 0.045, hueDegrees: 142.9),
            requestedTitle: PosterOKLCH(lightness: 0.60, chroma: 0.04, hueDegrees: 142.9),
            inkMode: .dark
        )
        for (name, palette) in [
            ("v2-edge-band-deep", deepPalette),
            ("v2-edge-band-light", lightPalette),
        ] {
            try assertSnapshot(
                ExhibitionPosterCover(
                    title: "RESONANCE",
                    eyebrow: "SOLO EXHIBITION",
                    footer: "2026",
                    language: .english,
                    seed: 31,
                    paletteVersion: .v1,
                    palette: palette,
                    aspectRatio: .landscapeFourToThree,
                    layoutOverride: .edgeBand
                ),
                named: name,
                size: CGSize(width: 400, height: 300)
            )
        }
    }

    func testNineWordArabicTitleDoesNotTruncate() throws {
        try assertSnapshot(
            cover(
                title: "بين الذاكرة والمدينة والضوء والظل والزمن والمكان والجسد والصوت",
                language: .arabic,
                layout: .rightToLeftBlock,
                alignment: .trailing,
                aspectRatio: .landscapeFourToThree
            ),
            named: "4x3-arabic-nine-word-no-truncation",
            size: CGSize(width: 400, height: 300)
        )
    }

    func testExtremeSpanishTitleUsesWordBoundaryWrappingWithoutTruncation() throws {
        try assertSnapshot(
            cover(
                title: "Cartografías para un futuro todavía desconocido entre la memoria fragmentada del paisaje urbano y los cuerpos que regresan después de la última luz",
                language: .spanish,
                layout: .denseEditorial,
                alignment: .leading,
                aspectRatio: .landscapeFourToThree
            ),
            named: "4x3-spanish-extreme-no-truncation",
            size: CGSize(width: 400, height: 300)
        )
    }

    func testRealWorldInputBoundariesAtFourByThree() throws {
        let cases: [(String, String, PosterLanguage)] = [
            (
                "boundary-ultra-long-mixed",
                "未來 Future 記憶 Memory 循環城市 Archives of a City That Has Not Yet Arrived",
                .automatic
            ),
            ("boundary-single-word", "VOID", .english),
            ("boundary-punctuation-year", "「時間的形狀」(2026) — 記憶／城市", .automatic),
            (
                "boundary-uppercase-english",
                "ARCHIVES OF THE CITY THAT HAS NOT YET ARRIVED",
                .english
            ),
            ("boundary-newlines", "流動的邊界\nTHE EDGE OF MOTION\n2026", .automatic),
        ]
        for (name, title, language) in cases {
            try assertSnapshot(
                ExhibitionPosterCover(
                    title: title,
                    eyebrow: "EXHIBITION PREVIEW",
                    footer: "2026",
                    language: language,
                    seed: 27,
                    paletteVersion: .v1,
                    aspectRatio: .landscapeFourToThree
                ),
                named: name,
                size: CGSize(width: 400, height: 300)
            )
        }
    }

    func testCJKReadOrderAcrossEveryNonVerticalDisplayAndStackLayout() throws {
        let layouts: [PosterTitleLayout] = [
            .monumental,
            .stacked,
            .splitGrid,
            .edgeBand,
            .bilingualCross,
            .denseEditorial,
        ]
        let titles = [("一二三四", 4), ("一二三四五六", 6)]
        for layout in layouts {
            for (title, characterCount) in titles {
                try assertSnapshot(
                    cover(
                        title: title,
                        language: layout == .bilingualCross ? .chineseEnglish : .chinese,
                        layout: layout,
                        alignment: .leading,
                        aspectRatio: .landscapeFourToThree
                    ),
                    named: "cjk-read-order-\(layout.rawValue)-\(characterCount)-characters",
                    size: CGSize(width: 400, height: 300)
                )
            }
        }
    }

    private func cover(
        title: String,
        language: PosterLanguage,
        layout: PosterTitleLayout,
        alignment: PosterTitleAlignment?,
        aspectRatio: PosterAspectRatio
    ) -> some View {
        let accent: Color? = layout == .verticalColumns
            ? Color(red: 0.66, green: 0.48, blue: 0.18)
            : nil
        return ExhibitionPosterCover(
            title: title,
            eyebrow: language == .arabic ? "معرض الفن المعاصر" : "CONTEMPORARY ART",
            footer: "2026",
            language: language,
            seed: 17,
            paletteVersion: .v1,
            palette: .mutedPalette(
                title: title,
                seed: 17,
                paletteVersion: .v1,
                accent: accent
            ),
            aspectRatio: aspectRatio,
            layoutOverride: layout,
            alignmentOverride: alignment
        )
    }

    private func assertSnapshot<V: View>(
        _ view: V,
        named name: String,
        size: CGSize,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let rendered = try renderPNG(view, size: size)
        let directory = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("__Snapshots__", isDirectory: true)
        let baseline = directory.appendingPathComponent("\(name).png")
        let environment = ProcessInfo.processInfo.environment
        let selectivelyRecorded = Set(
            environment["RECORD_SNAPSHOT_NAMES", default: ""]
                .split(separator: ",")
                .map(String.init)
        )
        if environment["RECORD_SNAPSHOTS"] == "1" || selectivelyRecorded.contains(name) {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try rendered.write(to: baseline, options: .atomic)
            return
        }
        guard FileManager.default.fileExists(atPath: baseline.path) else {
            XCTFail("Missing snapshot baseline: \(baseline.path)", file: file, line: line)
            return
        }
        let expected = try Data(contentsOf: baseline)
        XCTAssertEqual(
            try pixelBytes(in: rendered),
            try pixelBytes(in: expected),
            "Snapshot differs: \(name)",
            file: file,
            line: line
        )
    }

    private func renderPNG<V: View>(_ view: V, size: CGSize) throws -> Data {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        renderer.scale = 2
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let representation = NSBitmapImageRep(data: tiff),
              let png = representation.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return png
    }

    private func pixelBytes(in png: Data) throws -> Data {
        guard let representation = NSBitmapImageRep(data: png),
              let bytes = representation.bitmapData else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return Data(bytes: bytes, count: representation.bytesPerRow * representation.pixelsHigh)
    }
}
