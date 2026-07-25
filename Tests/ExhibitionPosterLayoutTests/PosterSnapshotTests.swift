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
        let firstRender = try renderPNG(view, size: size)
        XCTAssertEqual(firstRender, try renderPNG(view, size: size))

        let raster = try snapshotRaster(in: firstRender)
        let tolerancePixelCount = Int(
            Double(raster.width * raster.height)
                * SnapshotPixelComparison.maximumAllowedChangedPixelRatio
        )
        let toleranceBoundary = try png(
            byChangingFirstPixelsIn: firstRender,
            count: tolerancePixelCount,
            channelDifference: 1
        )
        XCTAssertTrue(
            try compareSnapshotPixels(
                rendered: toleranceBoundary,
                expected: firstRender
            ).isWithinTolerance
        )

        let channelLimitExceeded = try png(
            byChangingFirstPixelsIn: firstRender,
            count: 1,
            channelDifference: 2
        )
        XCTAssertFalse(
            try compareSnapshotPixels(
                rendered: channelLimitExceeded,
                expected: firstRender
            ).isWithinTolerance
        )

        let pixelRatioExceeded = try png(
            byChangingFirstPixelsIn: firstRender,
            count: tolerancePixelCount + 1,
            channelDifference: 1
        )
        XCTAssertFalse(
            try compareSnapshotPixels(
                rendered: pixelRatioExceeded,
                expected: firstRender
            ).isWithinTolerance
        )

        let shiftedRender = try renderPNG(view.offset(x: 1), size: size)
        XCTAssertFalse(
            try compareSnapshotPixels(
                rendered: shiftedRender,
                expected: firstRender
            ).isWithinTolerance
        )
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
        let comparison = try compareSnapshotPixels(rendered: rendered, expected: expected)
        XCTAssertTrue(
            comparison.isWithinTolerance,
            comparison.failureMessage(for: name),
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

    private func compareSnapshotPixels(
        rendered: Data,
        expected: Data
    ) throws -> SnapshotPixelComparison {
        let renderedRaster = try snapshotRaster(in: rendered)
        let expectedRaster = try snapshotRaster(in: expected)
        guard renderedRaster.width == expectedRaster.width,
              renderedRaster.height == expectedRaster.height else {
            return SnapshotPixelComparison(
                maximumChannelDifference: 255,
                changedPixelCount: 0,
                totalPixelCount: 0,
                structuralMismatch: """
                dimensions \(renderedRaster.width)x\(renderedRaster.height) rendered vs \
                \(expectedRaster.width)x\(expectedRaster.height) golden
                """
            )
        }
        guard renderedRaster.bytesPerPixel == expectedRaster.bytesPerPixel else {
            return SnapshotPixelComparison(
                maximumChannelDifference: 255,
                changedPixelCount: 0,
                totalPixelCount: 0,
                structuralMismatch: """
                pixel formats \(renderedRaster.bytesPerPixel) rendered bytes/pixel vs \
                \(expectedRaster.bytesPerPixel) golden bytes/pixel
                """
            )
        }

        var maximumChannelDifference = 0
        var changedPixelCount = 0
        let totalPixelCount = renderedRaster.width * renderedRaster.height

        // Fixed-coordinate comparison is intentional: no alignment, translation, blur,
        // or resampling is allowed to hide a layout displacement.
        for y in 0 ..< renderedRaster.height {
            for x in 0 ..< renderedRaster.width {
                let renderedOffset = y * renderedRaster.bytesPerRow
                    + x * renderedRaster.bytesPerPixel
                let expectedOffset = y * expectedRaster.bytesPerRow
                    + x * expectedRaster.bytesPerPixel
                var pixelChanged = false

                for channel in 0 ..< renderedRaster.bytesPerPixel {
                    let channelDifference = abs(
                        Int(renderedRaster.bytes[renderedOffset + channel])
                            - Int(expectedRaster.bytes[expectedOffset + channel])
                    )
                    maximumChannelDifference = max(
                        maximumChannelDifference,
                        channelDifference
                    )
                    pixelChanged = pixelChanged || channelDifference > 0
                }
                changedPixelCount += pixelChanged ? 1 : 0
            }
        }

        return SnapshotPixelComparison(
            maximumChannelDifference: maximumChannelDifference,
            changedPixelCount: changedPixelCount,
            totalPixelCount: totalPixelCount,
            structuralMismatch: nil
        )
    }

    private func snapshotRaster(in png: Data) throws -> SnapshotRaster {
        guard let representation = NSBitmapImageRep(data: png),
              let bitmapData = representation.bitmapData,
              !representation.isPlanar,
              representation.bitsPerSample == 8,
              representation.bitsPerPixel.isMultiple(of: 8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return SnapshotRaster(
            width: representation.pixelsWide,
            height: representation.pixelsHigh,
            bytesPerRow: representation.bytesPerRow,
            bytesPerPixel: representation.bitsPerPixel / 8,
            bytes: [UInt8](
                Data(
                    bytes: bitmapData,
                    count: representation.bytesPerRow * representation.pixelsHigh
                )
            )
        )
    }

    private func png(
        byChangingFirstPixelsIn source: Data,
        count: Int,
        channelDifference: UInt8
    ) throws -> Data {
        guard let representation = NSBitmapImageRep(data: source),
              let bitmapData = representation.bitmapData,
              !representation.isPlanar,
              representation.bitsPerSample == 8,
              representation.bitsPerPixel.isMultiple(of: 8) else {
            throw CocoaError(.fileReadCorruptFile)
        }

        let pixelCount = min(count, representation.pixelsWide * representation.pixelsHigh)
        let bytesPerPixel = representation.bitsPerPixel / 8
        for pixel in 0 ..< pixelCount {
            let x = pixel % representation.pixelsWide
            let y = pixel / representation.pixelsWide
            let offset = y * representation.bytesPerRow + x * bytesPerPixel
            let original = bitmapData[offset]
            bitmapData[offset] = original <= UInt8.max - channelDifference
                ? original + channelDifference
                : original - channelDifference
        }

        guard let png = representation.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return png
    }

    private struct SnapshotRaster {
        let width: Int
        let height: Int
        let bytesPerRow: Int
        let bytesPerPixel: Int
        let bytes: [UInt8]
    }

    private struct SnapshotPixelComparison {
        static let maximumAllowedChannelDifference = 1
        static let maximumAllowedChangedPixelRatio = 0.002

        let maximumChannelDifference: Int
        let changedPixelCount: Int
        let totalPixelCount: Int
        let structuralMismatch: String?

        var changedPixelRatio: Double {
            guard totalPixelCount > 0 else { return 1 }
            return Double(changedPixelCount) / Double(totalPixelCount)
        }

        var isWithinTolerance: Bool {
            structuralMismatch == nil
                && maximumChannelDifference <= Self.maximumAllowedChannelDifference
                && changedPixelRatio <= Self.maximumAllowedChangedPixelRatio
        }

        func failureMessage(for name: String) -> String {
            if let structuralMismatch {
                return "Snapshot differs: \(name); \(structuralMismatch)"
            }
            return """
            Snapshot differs: \(name); maximum channel difference \
            \(maximumChannelDifference)/255 (allowed ≤ \
            \(Self.maximumAllowedChannelDifference)/255), changed pixels \
            \(changedPixelCount)/\(totalPixelCount) = \
            \(String(format: "%.6f%%", changedPixelRatio * 100)) (allowed ≤ \
            \(String(format: "%.1f%%", Self.maximumAllowedChangedPixelRatio * 100)))
            """
        }
    }
}
