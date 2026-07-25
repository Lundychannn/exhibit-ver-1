import AppKit
import SwiftUI
import XCTest
@testable import ExhibitionPosterLayout

@MainActor
final class PosterResponsiveLayoutTests: XCTestCase {
    func testWidthThresholdsUnloadWholeRolesAtStrictBoundaries() {
        XCTAssertEqual(PosterCoverResponsivePolicy.visibility(renderWidth: 168).tier, .full)
        XCTAssertEqual(PosterCoverResponsivePolicy.visibility(renderWidth: 167.999).tier, .titleAndSecondary)
        XCTAssertEqual(PosterCoverResponsivePolicy.visibility(renderWidth: 112).tier, .titleAndSecondary)
        XCTAssertEqual(PosterCoverResponsivePolicy.visibility(renderWidth: 111.999).tier, .titleOnly)
        XCTAssertTrue(PosterCoverResponsivePolicy.visibility(renderWidth: 168).showsMetadata)
        XCTAssertFalse(PosterCoverResponsivePolicy.visibility(renderWidth: 167).showsMetadata)
        XCTAssertFalse(PosterCoverResponsivePolicy.visibility(renderWidth: 111).showsSecondaryTitle)
    }

    func testAcceptanceWallCardsDoNotInjectQAStringsIntoTheCover() throws {
        let workspace = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        for relativePath in [
            "Sources/NinthBatchPreviewRenderer/main.swift",
            "Sources/HangingWallPreviewRenderer/main.swift",
            "Sources/EleventhBatchPreviewRenderer/main.swift",
        ] {
            let source = try String(
                contentsOf: workspace.appendingPathComponent(relativePath),
                encoding: .utf8
            )
            guard let surfaceStart = source.range(of: "HangingWallSurface(plan: plan)")?.lowerBound,
                  let grayscaleEnd = source.range(
                    of: ".grayscale(grayscale ? 1 : 0)",
                    range: surfaceStart..<source.endIndex
                  )?.upperBound else {
                XCTFail("Acceptance card section not found in \(relativePath)")
                continue
            }
            let cardCall = source[surfaceStart..<grayscaleEnd]
            XCTAssertFalse(cardCall.contains("eyebrow:"), relativePath)
            XCTAssertFalse(cardCall.contains("footer:"), relativePath)
            XCTAssertFalse(cardCall.contains("FEATURED"), relativePath)
            XCTAssertFalse(cardCall.contains("★★★★★"), relativePath)
        }
    }

    func testTenthBatchComparatorOwnsNoTranslationMappingOrResearchOverlay() throws {
        let workspace = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let source = try String(
            contentsOf: workspace.appendingPathComponent("Sources/TenthBatchPreviewRenderer/main.swift"),
            encoding: .utf8
        )
        XCTAssertFalse(source.contains("ResearchSecondary"))
        XCTAssertFalse(source.contains("ResearchTranslationCover"))
        XCTAssertFalse(source.contains("ProposedFamily"))
        XCTAssertTrue(source.contains("PosterTranslationVoiceAssignment"))
        XCTAssertTrue(source.contains("ExhibitionPosterCover"))
    }

    func testEverySecondaryRecipeDiffersFromPrimaryOnAtLeastTwoAxes() {
        for language in PosterLanguage.allCases {
            let primary = PosterRoleStyleSheet.primary(language: language)
            for recipe in PosterSecondaryStyleRecipe.allCases {
                let style = PosterRoleStyleSheet.secondary(language: language, recipe: recipe)
                XCTAssertEqual(primary.role, .primary)
                XCTAssertEqual(style.role, .secondary)
                XCTAssertEqual(primary.language, language)
                XCTAssertEqual(style.language, language)
                XCTAssertGreaterThanOrEqual(
                    style.differentiatedAxisCount(from: primary),
                    2,
                    "language=\(language), recipe=\(recipe)"
                )
                XCTAssertLessThan(style.fontSizeRatio, primary.fontSizeRatio)
                XCTAssertLessThan(style.weight, primary.weight)
            }
        }
    }

    func testFrozenTranslationVoiceFamilyAssignments() {
        let f1Layouts: Set<PosterTitleLayout> = [
            .monumental, .stacked, .splitGrid, .bilingualCross, .denseEditorial,
        ]
        let f2Layouts: Set<PosterTitleLayout> = [
            .verticalColumns, .edgeBand, .rightToLeftBlock,
        ]
        for layout in PosterTitleLayout.allCases {
            let family = PosterTranslationVoiceAssignment.family(for: layout)
            XCTAssertEqual(family, f1Layouts.contains(layout) ? .f1QuietField : .f2AxialSignal)
            XCTAssertEqual(
                PosterTranslationVoiceAssignment.recipe(for: layout),
                f1Layouts.contains(layout) ? .quietRegular : .spacedSemibold
            )
            XCTAssertTrue(f1Layouts.contains(layout) || f2Layouts.contains(layout))
        }
        for motif in PosterMotif.allCases {
            let expected: PosterTranslationVoiceFamily = [
                PosterMotif.arc, .diagonalLine, .colorBand,
            ].contains(motif) ? .f2AxialSignal : .f3BalancedGeometry
            XCTAssertEqual(PosterTranslationVoiceAssignment.family(for: motif), expected)
        }
        for pattern in PosterPattern.allCases {
            XCTAssertEqual(
                PosterTranslationVoiceAssignment.family(for: pattern),
                .f3BalancedGeometry
            )
        }
    }

    func testEveryLayoutFiveLanguagesAndThreeWidthsObeysSecondaryContract() {
        let fixtures: [(String, String, PosterLanguage)] = [
            ("ذاكرة المكان", "MEMORY OF PLACE", .arabic),
            ("เวลาและร่องรอย", "TIME AND TRACE", .thai),
            ("明日檔案", "ARCHIVE OF TOMORROW", .chineseEnglish),
            ("光の余白", "THE SPACE OF LIGHT", .japaneseEnglish),
            ("경계의 리듬", "RHYTHM OF BORDERS", .korean),
        ]
        let widths: [CGFloat] = [111, 112, 348]
        let engine = PosterLayoutEngine()
        for layout in PosterTitleLayout.allCases {
            let recipe = PosterTranslationVoiceAssignment.recipe(for: layout)
            for (title, secondary, language) in fixtures {
                let primaryStyle = PosterRoleStyleSheet.primary(language: language)
                let secondaryStyle = PosterRoleStyleSheet.secondary(language: .english, recipe: recipe)
                XCTAssertGreaterThanOrEqual(
                    secondaryStyle.differentiatedAxisCount(from: primaryStyle),
                    2,
                    "three-axis guard: \(layout), \(language)"
                )
                for width in widths {
                    let size = CGSize(width: width, height: width / 0.75)
                    let visibility = PosterCoverResponsivePolicy.visibility(renderWidth: width)
                    if layout == .bilingualCross {
                        let source = engine.plan(
                            title: title,
                            secondaryTitle: secondary,
                            language: language,
                            seed: 47,
                            layoutOverride: layout
                        )
                        let plan = PosterBilingualLayoutPlanner.plan(
                            title: title,
                            secondaryTitle: secondary,
                            language: source.language,
                            lineCount: source.lineCount,
                            variation: source.variation,
                            size: size,
                            visibility: visibility,
                            recipe: recipe,
                            seed: 47
                        )
                        assertSecondaryContract(
                            renders: plan.rendersSecondary,
                            anchor: plan.secondaryAnchor,
                            bounds: plan.secondaryGlyphBounds,
                            inside: plan.isInsideCanvas,
                            clearance: plan.actualClearance,
                            required: plan.requiredClearance,
                            width: width,
                            label: "\(layout)/\(language)"
                        )
                    } else {
                        let plan = PosterSecondaryLayoutPlanner.plan(
                            secondaryTitle: secondary,
                            layout: layout,
                            variation: 47,
                            size: size,
                            visibility: visibility,
                            recipe: recipe,
                            seed: 47
                        )
                        assertSecondaryContract(
                            renders: plan.rendersSecondary,
                            anchor: plan.anchor,
                            bounds: plan.glyphBounds,
                            inside: plan.isInsideCanvas,
                            clearance: plan.actualClearance,
                            required: plan.requiredClearance,
                            width: width,
                            label: "\(layout)/\(language)"
                        )
                    }
                }
            }
        }
    }

    func testSafeAnchorSelectionIsDeterministicAndSeedDiverse() {
        let size = CGSize(width: 348, height: 464)
        let visibility = PosterCoverResponsivePolicy.visibility(renderWidth: size.width)
        for layout in PosterTitleLayout.allCases where layout != .bilingualCross {
            let recipe = PosterTranslationVoiceAssignment.recipe(for: layout)
            let first = PosterSecondaryLayoutPlanner.plan(
                secondaryTitle: "OPEN FIELD",
                layout: layout,
                variation: 2,
                size: size,
                visibility: visibility,
                recipe: recipe,
                seed: 19
            )
            let repeated = PosterSecondaryLayoutPlanner.plan(
                secondaryTitle: "OPEN FIELD",
                layout: layout,
                variation: 2,
                size: size,
                visibility: visibility,
                recipe: recipe,
                seed: 19
            )
            XCTAssertEqual(first, repeated, "determinism: \(layout)")
            let anchors = Set((0..<64).compactMap { seed in
                PosterSecondaryLayoutPlanner.plan(
                    secondaryTitle: "OPEN FIELD",
                    layout: layout,
                    variation: 2,
                    size: size,
                    visibility: visibility,
                    recipe: recipe,
                    seed: seed
                ).anchor
            })
            XCTAssertGreaterThan(anchors.count, 1, "seed diversity: \(layout)")
        }

        let bilingualAnchors = Set((0..<64).compactMap { seed in
            PosterBilingualLayoutPlanner.plan(
                title: "เวลาและร่องรอย",
                secondaryTitle: "TIME AND TRACE",
                language: .thai,
                lineCount: 2,
                variation: 2,
                size: size,
                visibility: visibility,
                recipe: PosterTranslationVoiceAssignment.recipe(for: .bilingualCross),
                seed: seed
            ).secondaryAnchor
        })
        XCTAssertGreaterThan(bilingualAnchors.count, 1, "seed diversity: bilingualCross")
    }

    func testFiveBilingualRegressionPairsNeverOverlapAndStayInsideCanvas() {
        let cases: [(String, String, PosterLanguage)] = [
            ("ذاكرة المكان", "MEMORY OF PLACE", .arabic),
            ("เวลาและร่องรอย", "TIME AND TRACE", .thai),
            ("明日檔案", "ARCHIVE OF TOMORROW", .chineseEnglish),
            ("光の余白", "THE SPACE OF LIGHT", .japaneseEnglish),
            ("경계의 리듬", "RHYTHM OF BORDERS", .korean),
        ]
        let widths: [CGFloat] = [56, 80, 111, 112, 140, 167, 168, 220, 348, 400]
        let engine = PosterLayoutEngine()
        for (title, secondary, language) in cases {
            for width in widths {
                for variation in 0..<12 {
                    let sourcePlan = engine.plan(
                        title: title,
                        secondaryTitle: secondary,
                        language: language,
                        seed: variation,
                        layoutOverride: .bilingualCross
                    )
                    let plan = PosterBilingualLayoutPlanner.plan(
                        title: title,
                        secondaryTitle: secondary,
                        language: sourcePlan.language,
                        lineCount: sourcePlan.lineCount,
                        variation: variation,
                        size: CGSize(width: width, height: width / 0.75),
                        visibility: PosterCoverResponsivePolicy.visibility(renderWidth: width),
                        recipe: .spacedSemibold
                    )
                    XCTAssertTrue(plan.isInsideCanvas, "\(title), W=\(width), V=\(variation)")
                    XCTAssertTrue(plan.hasRequiredClearance, "\(title), W=\(width), V=\(variation)")
                    if width < PosterCoverResponsivePolicy.secondaryRemovalWidth {
                        XCTAssertFalse(plan.rendersSecondary)
                    }
                    if plan.rendersSecondary {
                        XCTAssertNotNil(plan.secondaryGlyphBounds)
                        XCTAssertGreaterThanOrEqual(
                            plan.actualClearance ?? -1,
                            plan.requiredClearance - 0.000_1
                        )
                    }
                }
            }
        }
    }

    func testWideRegressionPairsRetainSecondaryInsteadOfUnnecessarilyUnloadingIt() {
        let cases: [(String, String, PosterLanguage)] = [
            ("ذاكرة المكان", "MEMORY OF PLACE", .arabic),
            ("เวลาและร่องรอย", "TIME AND TRACE", .thai),
            ("明日檔案", "ARCHIVE OF TOMORROW", .chineseEnglish),
            ("光の余白", "THE SPACE OF LIGHT", .japaneseEnglish),
            ("경계의 리듬", "RHYTHM OF BORDERS", .korean),
        ]
        for (title, secondary, language) in cases {
            let plan = PosterBilingualLayoutPlanner.plan(
                title: title,
                secondaryTitle: secondary,
                language: language,
                lineCount: 2,
                variation: 0,
                size: CGSize(width: 348, height: 464),
                visibility: PosterCoverResponsivePolicy.visibility(renderWidth: 348),
                recipe: .spacedSemibold
            )
            XCTAssertTrue(plan.rendersSecondary, title)
        }
    }

    func testCappedSingleViewportKeepsThaiEnglishInsideTheVisibleCrop() {
        let viewport = CGSize(width: 278.4, height: 299.28)
        let plan = PosterBilingualLayoutPlanner.plan(
            title: "เวลาและร่องรอย",
            secondaryTitle: "TIME AND TRACE",
            language: .thai,
            lineCount: 2,
            variation: 7,
            size: viewport,
            visibility: PosterCoverResponsivePolicy.visibility(renderWidth: viewport.width),
            recipe: .spacedSemibold
        )
        XCTAssertTrue(plan.isInsideCanvas)
        XCTAssertTrue(plan.hasRequiredClearance)
        XCTAssertTrue(plan.rendersSecondary)
        XCTAssertLessThanOrEqual(plan.secondaryGlyphBounds?.maxY ?? .infinity, viewport.height)
    }

    func testCappedSingleActualRenderHasNoTextOnOuterCropBoundary() throws {
        let viewport = CGSize(width: 278.4, height: 299.28)
        let nativeHeight = viewport.width / 0.75
        let cover = ExhibitionPosterCover(
            title: "เวลาและร่องรอย",
            secondaryTitle: "TIME AND TRACE",
            language: .thai,
            seed: 20_260_707,
            paletteVersion: .v2,
            palette: PosterPalette(
                background: .white,
                titleColor: .black,
                accent: .black
            ),
            aspectRatio: PosterAspectRatio(width: 3, height: 4),
            layoutOverride: .bilingualCross,
            visibleViewportAspectRatio: viewport.width / viewport.height
        )
        .frame(width: viewport.width, height: nativeHeight)
        .frame(width: viewport.width, height: viewport.height)
        .clipped()
        let png = try renderPNG(cover, size: viewport)
        try assertNoTextTouchesCropBoundary(
            png,
            layout: .bilingualCross,
            sourceWidth: viewport.width,
            title: "เวลาและร่องรอย / capped single"
        )
    }

    func testNarrowWidthRenderingHasNoTextColoredPixelsOnCropBoundary() throws {
        let fixtures: [(PosterTitleLayout, String, String?, PosterLanguage)] = [
            (.monumental, "迴響", nil, .chinese),
            (.stacked, "記憶の輪郭", nil, .japanese),
            (.verticalColumns, "「時間」12", nil, .japanese),
            (.splitGrid, "기억 시간 흐르는 형태", nil, .korean),
            (.edgeBand, "RESONANCE", nil, .english),
            (.bilingualCross, "ذاكرة المكان", "MEMORY OF PLACE", .arabic),
            (.rightToLeftBlock, "أصداء المكان", nil, .arabic),
            (.denseEditorial, "The Shape of Time and Other Possible Futures", nil, .english),
        ]
        for width in [CGFloat(56), 80, 111, 112, 140, 167] {
            for (layout, title, secondary, language) in fixtures {
                let seed = try seedWithoutDecoration(title: title)
                let png = try renderPNG(
                    ExhibitionPosterCover(
                        title: title,
                        secondaryTitle: secondary,
                        eyebrow: "SHOULD UNLOAD",
                        footer: "VENUE · 2026",
                        language: language,
                        seed: seed,
                        paletteVersion: .v1,
                        palette: PosterPalette(
                            background: .white,
                            titleColor: .black,
                            accent: .black
                        ),
                        aspectRatio: PosterAspectRatio(width: 3, height: 4),
                        layoutOverride: layout
                    ),
                    size: CGSize(width: width, height: width / 0.75)
                )
                try assertNoTextTouchesCropBoundary(
                    png,
                    layout: layout,
                    sourceWidth: width,
                    title: title
                )
            }
        }
    }

    private func seedWithoutDecoration(title: String) throws -> Int {
        for seed in 0..<20_000 {
            let plan = PosterDecorationPlan.generate(
                title: title,
                seed: seed,
                paletteVersion: .v1
            )
            if plan.motif == .none, plan.pattern == .none { return seed }
        }
        throw CocoaError(.validationMissingMandatoryProperty)
    }

    private func assertSecondaryContract(
        renders: Bool,
        anchor: PosterSecondaryAnchor?,
        bounds: CGRect?,
        inside: Bool,
        clearance: CGFloat?,
        required: CGFloat,
        width: CGFloat,
        label: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        if width < PosterCoverResponsivePolicy.secondaryRemovalWidth {
            XCTAssertFalse(renders, label, file: file, line: line)
            XCTAssertNil(anchor, label, file: file, line: line)
            XCTAssertNil(bounds, label, file: file, line: line)
            return
        }
        XCTAssertTrue(renders, label, file: file, line: line)
        XCTAssertNotNil(anchor, label, file: file, line: line)
        XCTAssertNotNil(bounds, label, file: file, line: line)
        XCTAssertTrue(inside, label, file: file, line: line)
        XCTAssertGreaterThanOrEqual(
            clearance ?? -1,
            required - 0.000_1,
            label,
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

    private func assertNoTextTouchesCropBoundary(
        _ png: Data,
        layout: PosterTitleLayout,
        sourceWidth: CGFloat,
        title: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        guard let image = NSBitmapImageRep(data: png) else {
            XCTFail("Unreadable PNG", file: file, line: line)
            return
        }
        let edgeDepth = 2
        func isNearBlack(_ color: NSColor) -> Bool {
            guard let rgb = color.usingColorSpace(.deviceRGB) else { return false }
            return rgb.alphaComponent > 0.8
                && rgb.redComponent < 0.10
                && rgb.greenComponent < 0.10
                && rgb.blueComponent < 0.10
        }
        func isNearWhite(_ color: NSColor) -> Bool {
            guard let rgb = color.usingColorSpace(.deviceRGB) else { return false }
            return rgb.alphaComponent > 0.8
                && rgb.redComponent > 0.94
                && rgb.greenComponent > 0.94
                && rgb.blueComponent > 0.94
        }
        var violation = false
        let bandWidth = min(
            image.pixelsWide,
            Int((max(sourceWidth * 0.22, 28) * 2).rounded())
        )
        let bandOnLeft = image.colorAt(x: 1, y: 1).map(isNearBlack) == true
        for y in 0..<image.pixelsHigh {
            for x in 0..<image.pixelsWide {
                let isEdge = x < edgeDepth || x >= image.pixelsWide - edgeDepth
                    || y < edgeDepth || y >= image.pixelsHigh - edgeDepth
                guard isEdge, let color = image.colorAt(x: x, y: y) else { continue }
                if layout == .edgeBand {
                    // The band itself intentionally reaches the edge; only its white glyphs may not.
                    let isVerticalEdge = y < edgeDepth || y >= image.pixelsHigh - edgeDepth
                    let isBandColumn = bandOnLeft ? x < bandWidth : x >= image.pixelsWide - bandWidth
                    if isVerticalEdge, isBandColumn, isNearWhite(color) { violation = true }
                } else if isNearBlack(color) {
                    violation = true
                }
            }
        }
        XCTAssertFalse(
            violation,
            "Text reaches the cropped edge: layout=\(layout), W=\(sourceWidth), title=\(title)",
            file: file,
            line: line
        )
    }
}
