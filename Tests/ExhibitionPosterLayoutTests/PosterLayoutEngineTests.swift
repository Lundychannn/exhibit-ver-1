import CoreText
import XCTest
@testable import ExhibitionPosterLayout

final class PosterLayoutEngineTests: XCTestCase {
    private let engine = PosterLayoutEngine()

    func testDetectsScriptsAndMixedTitles() {
        XCTAssertEqual(PosterLayoutEngine.detectLanguage(in: "未完成的風景"), .chinese)
        XCTAssertEqual(PosterLayoutEngine.detectLanguage(in: "記憶の輪郭"), .japanese)
        XCTAssertEqual(PosterLayoutEngine.detectLanguage(in: "기억의 형태"), .korean)
        XCTAssertEqual(PosterLayoutEngine.detectLanguage(in: "ศิลปะแห่งเวลา"), .thai)
        XCTAssertEqual(PosterLayoutEngine.detectLanguage(in: "أصداء المكان"), .arabic)
        XCTAssertEqual(PosterLayoutEngine.detectLanguage(in: "未完成 Landscapes"), .chineseEnglish)
        XCTAssertEqual(PosterLayoutEngine.detectLanguage(in: "記憶の Landscape"), .japaneseEnglish)
    }

    func testPureHanJapaneseUsesLanguageRecognizer() {
        XCTAssertEqual(PosterLayoutEngine.detectLanguage(in: "東京物語"), .japanese)
    }

    func testExplicitLanguageHasHighestPriority() {
        let plan = engine.plan(title: "東京物語", language: .chinese, seed: 1)
        XCTAssertEqual(plan.language, .chinese)
    }

    func testPhysicalCJKTitleFontsAreAvailable() {
        _ = PosterTypography.titleFont(size: 32, language: .chinese)
        _ = PosterTypography.titleFont(size: 32, language: .japanese)
        let names = Set(CTFontManagerCopyAvailablePostScriptNames() as? [String] ?? [])
        XCTAssertTrue(names.contains(PosterTypography.sourceHanSerifPostScriptName))
        XCTAssertTrue(names.contains(PosterTypography.hiraginoMinchoPostScriptName))
    }

    func testVeryShortTitleUsesDisplayLayout() {
        let plan = engine.plan(title: "回聲", language: .chinese, seed: 2)
        XCTAssertTrue([PosterTitleLayout.monumental, .edgeBand].contains(plan.layout))
        XCTAssertEqual(plan.titleUnits, 2)
    }

    func testLongTitleUsesDenseEditorialLayout() {
        let plan = engine.plan(
            title: "The Shape of Time and Other Possible Futures in a Changing World",
            language: .english
        )
        XCTAssertEqual(plan.layout, .denseEditorial)
        XCTAssertGreaterThanOrEqual(plan.chunks.count, 3)
    }

    func testArabicForcesDirectionAwareLayout() {
        let plan = engine.plan(title: "أصداء المكان", language: .automatic)
        XCTAssertEqual(plan.language, .arabic)
        XCTAssertTrue([PosterTitleAlignment.center, .trailing].contains(plan.alignment))
        XCTAssertEqual(plan.layout, .rightToLeftBlock)
    }

    func testSecondaryTitleSelectsBilingualCross() {
        let plan = engine.plan(
            title: "流動的邊界",
            secondaryTitle: "Fluid Boundaries",
            language: .chineseEnglish
        )
        XCTAssertEqual(plan.layout, .bilingualCross)
    }

    func testInterleavedBilingualTitleUsesOrderedScriptRunsWithoutDuplication() {
        let segments = PosterLayoutEngine.bilingualSegments(in: "未來 Future 記憶 Memory")
        XCTAssertEqual(segments.cjk, "未來記憶")
        XCTAssertEqual(segments.latin, "Future Memory")
    }

    func testPlanningAndPaletteAreDeterministicForSameTitleAndSeed() {
        let firstPlan = engine.plan(title: "Form Between Forms", language: .english, seed: 42)
        let secondPlan = engine.plan(title: "Form Between Forms", language: .english, seed: 42)
        let firstPalette = PosterPalette.mutedPalette(title: "Form Between Forms", seed: 42)
        let secondPalette = PosterPalette.mutedPalette(title: "Form Between Forms", seed: 42)
        XCTAssertEqual(firstPlan, secondPlan)
        XCTAssertEqual(firstPalette, secondPalette)
    }

    func testLatinLineBreakingPreservesReadingOrder() {
        let title = "The Shape of Time and Other Possible Futures"
        let chunks = PosterLayoutEngine.balancedChunks(title, count: 3, language: .english)
        XCTAssertEqual(chunks.joined(separator: " "), title)
    }

    func testWordCountEqualToLineCountProducesOneWordPerLine() {
        let chunks = PosterLayoutEngine.balancedChunks(
            "Form Memory Light",
            count: 3,
            language: .english
        )
        XCTAssertEqual(chunks, ["Form", "Memory", "Light"])
    }

    func testPlanLineCountAlwaysMatchesChunksCount() {
        let fixtures: [(String, PosterLanguage, PosterTitleLayout)] = [
            ("Form Memory Light", .english, .stacked),
            ("기억 시간", .korean, .stacked),
            ("東京現代美術館特別展", .japanese, .splitGrid),
            ("ศิลปะแห่งเวลาและความทรงจำ", .thai, .denseEditorial),
        ]
        for (title, language, layout) in fixtures {
            let plan = engine.plan(title: title, language: language, layoutOverride: layout)
            XCTAssertEqual(plan.lineCount, plan.chunks.count, title)
        }
    }

    func testTwoWordKoreanTitleStaysOnWordBoundaries() {
        let plan = engine.plan(
            title: "기억 시간",
            language: .korean,
            layoutOverride: .stacked
        )
        XCTAssertEqual(plan.chunks, ["기억", "시간"])
        XCTAssertEqual(plan.lineCount, 2)
    }

    func testCJKTokenizerPreservesWordsAndReadingOrder() {
        let title = "東京現代美術館特別展"
        let chunks = PosterLayoutEngine.balancedChunks(title, count: 3, language: .japanese)
        XCTAssertEqual(chunks.joined(), title)
        XCTAssertGreaterThan(chunks.count, 1)
        XCTAssertLessThanOrEqual(chunks.count, 3)
    }

    func testSemanticCJKConnectorsAvoidOrphansAtTokenizerBoundaries() {
        let exactCases: [(String, PosterLanguage, [String])] = [
            ("城市之聲", .chinese, ["城市", "之聲"]),
            ("記憶之間", .chinese, ["記憶", "之間"]),
        ]
        for (title, language, expected) in exactCases {
            XCTAssertEqual(
                PosterLayoutEngine.balancedChunks(title, count: 2, language: language),
                expected,
                title
            )
        }

        let japanese = PosterLayoutEngine.balancedChunks(
            "境界の光",
            count: 2,
            language: .japanese
        )
        XCTAssertTrue(japanese == ["境界", "の光"] || japanese == ["境界の光"])

        let indivisible = PosterLayoutEngine.balancedChunks(
            "山鳴谷應",
            count: 2,
            language: .chinese
        )
        XCTAssertTrue(indivisible == ["山鳴谷應"] || indivisible.map(\.count) == [2, 2])
    }

    func testFiveAndSevenCharacterCJKRegressionCasesHaveNoOrphanChunks() {
        let cases: [(String, PosterLanguage, Int)] = [
            ("城市之聲音", .chinese, 2),
            ("記憶的形狀", .chinese, 2),
            ("流動城市之聲音", .chinese, 3),
            ("記憶之間的光景", .chinese, 3),
        ]
        for (title, language, count) in cases {
            let chunks = PosterLayoutEngine.balancedChunks(title, count: count, language: language)
            XCTAssertEqual(chunks.joined(), title)
            XCTAssertFalse(chunks.contains { $0.count == 1 }, "orphan in \(title): \(chunks)")
            XCTAssertTrue(PosterLayoutEngine.chunksRespectTokenBoundaries(
                title: title,
                language: language,
                chunks: chunks
            ))
        }
    }

    func testEveryMultiChunkTitleAvoidsSingleCharacterLinesAcrossScripts() {
        let cases: [(String, PosterLanguage, Int)] = [
            ("城市之聲", .chinese, 2),
            ("境界の光", .japanese, 2),
            ("A Study of Light", .english, 4),
            ("Y la memoria", .spanish, 3),
            ("A B", .english, 2),
        ]
        for (title, language, count) in cases {
            let chunks = PosterLayoutEngine.balancedChunks(title, count: count, language: language)
            XCTAssertFalse(
                chunks.count > 1 && chunks.contains { $0.filter { !$0.isWhitespace }.count == 1 },
                "orphan in \(title): \(chunks)"
            )
        }
    }

    func testCJKOrphanInvariantHoldsAcrossEveryResolvedDirectionAndLayout() {
        let titles = ["城市之聲", "境界の光", "記憶之間", "流動城市之聲音"]
        for layout in PosterTitleLayout.allCases {
            for title in titles {
                let language: PosterLanguage = title.contains("の") ? .japanese : .chinese
                let plan = engine.plan(
                    title: title,
                    language: language,
                    seed: 45,
                    layoutOverride: layout
                )
                XCTAssertEqual(plan.lineCount, plan.chunks.count)
                XCTAssertEqual(plan.chunks.joined(), title)
                XCTAssertFalse(
                    plan.chunks.count > 1 && plan.chunks.contains { $0.count == 1 },
                    "\(layout.rawValue) orphan for \(title): \(plan.chunks)"
                )
            }
        }
    }

    func testThaiLineBreakingPreservesWordsAndReadingOrder() {
        let title = "ศิลปะแห่งเวลาและความทรงจำ"
        let chunks = PosterLayoutEngine.balancedChunks(title, count: 3, language: .thai)
        XCTAssertEqual(chunks.joined(), title)
        XCTAssertGreaterThan(chunks.count, 1)
    }

    func testVerticalPunctuationAndTateChuYokoTokens() {
        let tokens = PosterLayoutEngine.verticalTokens(in: "「記憶」12")
        XCTAssertEqual(tokens, [
            PosterVerticalToken(text: "﹁"),
            PosterVerticalToken(text: "記"),
            PosterVerticalToken(text: "憶"),
            PosterVerticalToken(text: "﹂"),
            PosterVerticalToken(text: "12", isTateChuYoko: true),
        ])
    }

    func testVerticalLayoutKeepsTateChuYokoOnTheReadingColumnAxis() {
        let plan = engine.plan(
            title: "「時間」12",
            language: .japanese,
            layoutOverride: .verticalColumns
        )
        XCTAssertEqual(plan.layout, .verticalColumns)
        XCTAssertEqual(plan.chunks, ["「時間」12"])
        XCTAssertEqual(plan.chunks.count, 1)
        XCTAssertEqual(
            PosterLayoutEngine.verticalTokens(in: try! XCTUnwrap(plan.chunks.first))?.last,
            PosterVerticalToken(text: "12", isTateChuYoko: true)
        )
    }

    func testResolvedLayoutIsTheSourceOfTruthAfterUnsafeOverrideFallback() {
        let plan = engine.plan(
            title: "記憶2026",
            language: .japanese,
            layoutOverride: .verticalColumns
        )
        XCTAssertEqual(plan.layout, .splitGrid)
        XCTAssertNotEqual(plan.layout, .verticalColumns)
    }

    func testQAParameterLabelUsesResolvedLayoutAndIncludesRequiredFields() {
        let title = "記憶2026"
        let seed = 24
        let plan = engine.plan(
            title: title,
            language: .japanese,
            seed: seed,
            layoutOverride: .verticalColumns
        )
        let parameters = PosterQAParameters(
            id: 13,
            seed: seed,
            palette: .mutedPalette(title: title, seed: seed),
            decoration: .generate(title: title, seed: seed),
            plan: plan,
            aspectRatio: .landscapeFourToThree
        )
        let label = parameters.formattedLines.joined(separator: " ")
        XCTAssertEqual(parameters.formattedLines.count, 3)
        for field in ["H", "L", "C", "A", "S", "B", "/", "z", "x", "y", "r", "α"] {
            XCTAssertTrue(label.contains(field), "missing QA field \(field)")
        }
        XCTAssertTrue(label.contains("s\(seed)"))
        XCTAssertTrue(label.contains(plan.layout.rawValue))
        XCTAssertFalse(label.contains(PosterTitleLayout.verticalColumns.rawValue))
    }

    func testSplitGridCoalescesTokenizerPrefixWithoutBreakingReadingOrder() {
        let title = "循環的城市未完成的明日檔案"
        let plan = engine.plan(
            title: title,
            language: .chinese,
            layoutOverride: .splitGrid
        )
        XCTAssertEqual(plan.layout, .splitGrid)
        XCTAssertEqual(plan.chunks.joined(), title)
        XCTAssertTrue(plan.chunks.contains { $0.contains("未完成") })
        XCTAssertFalse(plan.chunks.contains("未"))
    }

    func testChunkBoundariesMatchTokenizerBoundariesAcrossAllEightResolvedLayouts() {
        let fixtures: [(PosterTitleLayout, String, PosterLanguage, String)] = [
            (.monumental, "迴響", .chinese, ""),
            (.stacked, "記憶の輪郭", .japanese, ""),
            (.verticalColumns, "「時間」12", .japanese, ""),
            (.splitGrid, "循環的城市未完成的明日檔案", .chinese, ""),
            (.edgeBand, "RESONANCE", .english, " "),
            (.bilingualCross, "未來 Future 記憶 Memory", .chineseEnglish, ""),
            (.rightToLeftBlock, "أصداء المكان", .arabic, " "),
            (.denseEditorial, "The Shape of Time and Other Possible Futures", .english, " "),
        ]
        for (layout, title, language, separator) in fixtures {
            let plan = engine.plan(
                title: title,
                language: language,
                layoutOverride: layout,
                alignmentOverride: language == .arabic ? .trailing : nil
            )
            XCTAssertEqual(plan.layout, layout, title)
            let expected = separator.isEmpty
                ? title.filter { !$0.isWhitespace }
                : title.split(whereSeparator: { $0.isWhitespace }).joined(separator: separator)
            XCTAssertEqual(plan.chunks.joined(separator: separator), expected, title)
            XCTAssertEqual(plan.lineCount, plan.chunks.count, title)
            XCTAssertFalse(plan.chunks.contains(where: { $0.isEmpty }), title)
            XCTAssertTrue(
                PosterLayoutEngine.chunksRespectTokenBoundaries(
                    title: title,
                    language: language,
                    chunks: plan.chunks
                ),
                "intra-token chunk boundary in \(layout.rawValue): \(plan.chunks)"
            )
        }
    }

    func testTitleFlowPolicyUsesPlannedChunksAndNeverAllowsTruncation() {
        let tokenizerSensitiveLanguages: [PosterLanguage] = [
            .chinese,
            .japanese,
            .korean,
            .thai,
            .chineseEnglish,
            .japaneseEnglish,
        ]
        for layout in PosterTitleLayout.allCases {
            for language in PosterLanguage.allCases {
                let policy = PosterLayoutEngine.titleFlowPolicy(layout: layout, language: language)
                XCTAssertTrue(policy.rendersPlannedChunksIndividually, "\(layout)/\(language)")
                XCTAssertFalse(policy.allowsTruncation, "\(layout)/\(language)")
                XCTAssertEqual(policy.singleLineMinimumScaleFactor, 0.30, accuracy: 0.000_001)
                if tokenizerSensitiveLanguages.contains(language) {
                    XCTAssertEqual(policy.wrapping, .plannedChunksOnly, "\(layout)/\(language)")
                }
            }
        }
        XCTAssertEqual(
            PosterLayoutEngine.titleFlowPolicy(
                layout: .monumental,
                language: .chinese,
                titleUnits: 3
            ).singleLineMinimumScaleFactor,
            0.34,
            accuracy: 0.000_001
        )

        for language in [
            PosterLanguage.english,
            .spanish,
            .arabic,
            .swedish,
            .norwegian,
        ] {
            let viewWrappingLayouts = PosterTitleLayout.allCases.filter {
                PosterLayoutEngine.titleFlowPolicy(layout: $0, language: language).wrapping
                    == .wordBoundaryWithinChunk
            }
            XCTAssertEqual(viewWrappingLayouts, [.denseEditorial], "\(language)")
        }
    }

    func testExtremeTitlesPreserveTokenizerContentWithoutEllipsis() {
        let cases: [(String, PosterLanguage, PosterTitleLayout)] = [
            (
                "循環城市未完成明日檔案與時間記憶地景之間尚未抵達的未來考古學",
                .chinese,
                .denseEditorial
            ),
            (
                "بين الذاكرة والمدينة والضوء والظل والزمن والمكان والجسد والصوت",
                .arabic,
                .rightToLeftBlock
            ),
            (
                "Cartografías para un futuro todavía desconocido entre la memoria fragmentada del paisaje urbano y los cuerpos que regresan después de la última luz",
                .spanish,
                .denseEditorial
            ),
        ]
        let engine = PosterLayoutEngine()
        for (title, language, layout) in cases {
            let plan = engine.plan(
                title: title,
                language: language,
                seed: 36,
                layoutOverride: layout
            )
            let policy = PosterLayoutEngine.titleFlowPolicy(
                layout: plan.layout,
                language: plan.language,
                titleUnits: plan.titleUnits
            )
            XCTAssertFalse(policy.allowsTruncation)
            XCTAssertTrue(policy.rendersPlannedChunksIndividually)
            XCTAssertFalse(plan.chunks.contains { $0.contains("…") })
            XCTAssertGreaterThanOrEqual(
                PosterLayoutEngine.estimatedRequiredScaleFactor(for: plan),
                policy.singleLineMinimumScaleFactor - 0.000_001
            )
            XCTAssertGreaterThanOrEqual(
                PosterLayoutEngine.minimumRenderedMainTitleFontWidthRatio(
                    for: plan,
                    aspectRatio: .landscapeFourToThree
                ),
                PosterLayoutEngine.minimumRenderedMainTitleWidthRatio - 0.000_001
            )
            XCTAssertTrue(PosterLayoutEngine.chunksRespectTokenBoundaries(
                title: title,
                language: language,
                chunks: plan.chunks
            ))
        }
    }

    func testCapacityEscalatesLinesBeforeDenseEditorial() {
        let arabic = engine.plan(
            title: "بين الذاكرة والمدينة والضوء والظل والزمن والمكان والجسد والصوت",
            language: .arabic,
            layoutOverride: .rightToLeftBlock
        )
        XCTAssertEqual(arabic.layout, .rightToLeftBlock)
        XCTAssertGreaterThanOrEqual(arabic.lineCount, 3)
        XCTAssertGreaterThanOrEqual(
            PosterLayoutEngine.estimatedRequiredScaleFactor(for: arabic),
            0.30
        )

        let oversizedDisplay = engine.plan(
            title: "SUPERCALIFRAGILISTICEXPIALIDOCIOUSARCHITECTURES",
            language: .english,
            layoutOverride: .edgeBand
        )
        XCTAssertEqual(oversizedDisplay.layout, .denseEditorial)
        XCTAssertGreaterThanOrEqual(
            PosterLayoutEngine.estimatedRequiredScaleFactor(for: oversizedDisplay),
            0.30
        )
    }

    func testSplitGridKeepsMingRiDangAnOnTokenizerBoundaries() {
        let title = "循環城市未完成明日檔案"
        XCTAssertEqual(
            PosterLayoutEngine.tokenizationUnits(in: title, language: .chinese),
            ["循環", "城市", "未", "完成", "明日", "檔案"]
        )
        let plan = engine.plan(
            title: title,
            language: .chinese,
            layoutOverride: .splitGrid
        )
        XCTAssertEqual(plan.chunks, ["循環城市", "未完成", "明日檔案"])
        XCTAssertTrue(PosterLayoutEngine.chunksRespectTokenBoundaries(
            title: title,
            language: .chinese,
            chunks: plan.chunks
        ))
    }

    @MainActor
    func testNoUnspecifiedDropShadowAndOptionalEffectsDefaultOff() throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let sourceRoot = packageRoot.appendingPathComponent("Sources")
        let enumerator = try XCTUnwrap(FileManager.default.enumerator(
            at: sourceRoot,
            includingPropertiesForKeys: nil
        ))
        for case let file as URL in enumerator where file.pathExtension == "swift" {
            let source = try String(contentsOf: file, encoding: .utf8)
            XCTAssertFalse(source.contains(".shadow("), "unspecified shadow in \(file.path)")
        }
        XCTAssertFalse(ExhibitionPosterCover(title: "Invariant").usesBackgroundGradient)
    }

    func testHighRiskTitleViewsRenderChunkCollectionsInsteadOfWholeTitleText() throws {
        let testFile = URL(fileURLWithPath: #filePath)
        let sourceFile = testFile
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/ExhibitionPosterLayout/ExhibitionPosterCover.swift")
        let source = try String(contentsOf: sourceFile, encoding: .utf8)

        func section(from start: String, to end: String) throws -> Substring {
            guard let lower = source.range(of: start)?.lowerBound,
                  let upper = source.range(of: end, range: lower..<source.endIndex)?.lowerBound else {
                throw CocoaError(.validationMissingMandatoryProperty)
            }
            return source[lower..<upper]
        }

        let monumental = try section(from: "private func monumental(", to: "private func stacked(")
        let bilingual = try section(from: "private func bilingualCross(", to: "private func rightToLeftBlock(")
        let rightToLeft = try section(from: "private func rightToLeftBlock(", to: "private func denseEditorial(")

        XCTAssertTrue(monumental.contains("ForEach(Array(plan.chunks.enumerated())"))
        XCTAssertTrue(bilingual.contains("ForEach(Array(composition.primaryChunks.enumerated())"))
        XCTAssertTrue(bilingual.contains("ForEach(Array(composition.secondaryChunks.enumerated())"))
        XCTAssertTrue(rightToLeft.contains("ForEach(Array(plan.chunks.enumerated())"))
        for highRiskSection in [monumental, bilingual, rightToLeft] {
            XCTAssertFalse(highRiskSection.contains("Text(title)"))
        }
    }

    func testUnsupportedVerticalCharactersFallBackToHorizontalLayout() {
        let plan = engine.plan(
            title: "記憶2026",
            language: .japanese,
            layoutOverride: .verticalColumns
        )
        XCTAssertNotEqual(plan.layout, .verticalColumns)
        XCTAssertFalse(PosterLayoutEngine.isVerticalTitleSafe("記憶2026"))
    }

    func testMutedPaletteIsDeterministicAndMeetsContrastRequirements() throws {
        let palette = PosterPalette.mutedPalette(title: "記憶の輪郭", seed: 77)
        XCTAssertEqual(palette, PosterPalette.mutedPalette(title: "記憶の輪郭", seed: 77))
        XCTAssertEqual(
            palette.backgroundHSB,
            PosterPalette.mutedPalette(title: "記憶の輪郭", seed: 77).backgroundHSB
        )
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(palette.titleContrastRatio), 3.0)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(palette.metadataContrastRatio), 4.5)
        XCTAssertEqual(palette.paletteVersion, .v2)
        XCTAssertEqual(palette.scheme, .layeredV2)
    }

    func testLayeredPaletteIsDeterministicAndStaysInsideItsSelectedBand() throws {
        let configuration = PosterPaletteV2Specification.configuration
        for seed in 0..<2_000 {
            let title = "Layered palette \(seed)"
            let first = PosterPalette.mutedPalette(title: title, seed: seed, paletteVersion: .v2)
            let second = PosterPalette.mutedPalette(title: title, seed: seed, paletteVersion: .v2)
            XCTAssertEqual(first, second)
            let layer = try XCTUnwrap(first.layer)
            let band = try XCTUnwrap(configuration.bands.first { $0.layer == layer })
            let hsb = try XCTUnwrap(first.backgroundHSB)
            XCTAssertTrue(band.saturationRange.contains(hsb.saturation), "S \(seed)")
            XCTAssertTrue(band.brightnessRange.contains(hsb.brightness), "B \(seed)")
            XCTAssertEqual(first.inkMode, layer == .deep ? .light : .dark)
        }
    }

    func testLayerWeightsConvergeToThreeTwoOneWithinTolerance() {
        var counts = Dictionary(uniqueKeysWithValues: PosterPaletteLayer.allCases.map { ($0, 0) })
        let sampleCount = 12_000
        for seed in 0..<sampleCount {
            let palette = PosterPalette.mutedPalette(
                title: "Layer distribution",
                seed: seed,
                paletteVersion: .v2
            )
            counts[palette.layer!, default: 0] += 1
        }
        let expected: [PosterPaletteLayer: Double] = [
            .shallow: 3.0 / 6.0,
            .medium: 2.0 / 6.0,
            .deep: 1.0 / 6.0,
        ]
        for (layer, fraction) in expected {
            XCTAssertEqual(
                Double(counts[layer, default: 0]) / Double(sampleCount),
                fraction,
                accuracy: 0.025,
                layer.rawValue
            )
        }
    }

    func testLayeredContinuousHueNeverEndsInsideExcludedInterval() throws {
        let configuration = PosterPaletteV2Specification.configuration
        for seed in 0..<10_000 {
            let palette = PosterPalette.mutedPalette(
                title: "Continuous hue \(seed)",
                seed: seed,
                paletteVersion: .v2
            )
            let hue = try XCTUnwrap(palette.hueDegrees)
            let layer = try XCTUnwrap(palette.layer)
            XCTAssertGreaterThanOrEqual(hue, 0)
            XCTAssertLessThan(hue, 360)
            XCTAssertFalse(
                configuration.containsExcludedHue(hue, for: layer),
                "excluded \(layer.rawValue) hue \(hue)"
            )
        }
    }

    func testEveryPaletteLayerUsesItsOwnExclusionDefinition() throws {
        let configuration = PosterPaletteV2Specification.configuration
        var reached = Set<PosterPaletteLayer>()
        for seed in 0..<20_000 {
            let palette = PosterPalette.mutedPalette(
                title: "Layer exclusion \(seed)",
                seed: seed,
                paletteVersion: .v2
            )
            let layer = try XCTUnwrap(palette.layer)
            let hue = try XCTUnwrap(palette.hueDegrees)
            reached.insert(layer)
            XCTAssertFalse(configuration.containsExcludedHue(hue, for: layer))
        }
        XCTAssertEqual(reached, Set(PosterPaletteLayer.allCases))
        XCTAssertEqual(
            configuration.hueExclusions.first { $0.layer == .shallow }?.decision,
            .locked
        )
        XCTAssertTrue(configuration.hueExclusions.allSatisfy { $0.decision == .locked })
        XCTAssertEqual(configuration.excludedHueRanges(for: .medium), [45...75])
        XCTAssertEqual(configuration.excludedHueRanges(for: .deep), [45...100])
    }

    func testSplitMix64KnownVectorAndLargeUnsignedInput() {
        XCTAssertEqual(PosterPalette.splitMix64(0), 0xE220_A839_7B1D_CDAF)
        XCTAssertEqual(
            PosterPalette.splitMix64(UInt64.max),
            PosterPalette.splitMix64(UInt64.max)
        )
        XCTAssertNotEqual(
            PosterPalette.mixedUnit(0x8000_0000_0000_0000, stream: 1),
            PosterPalette.mixedUnit(0, stream: 1)
        )
    }

    func testLayeredHueSourceUsesAllowedArcMappingWithoutEscapeStepping() throws {
        let source = try String(
            contentsOf: URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("Sources/ExhibitionPosterLayout/PosterPaletteScheme.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(source.contains("hue(onAllowedArcs"))
        XCTAssertFalse(source.contains("exclusionEscapeStepDegrees"))
        XCTAssertFalse(source.contains("maximumExclusionEscapeAttempts"))
    }

    func testTenThousandSyntheticTitlesHaveUniformAllowedArcHueDistribution() throws {
        let configuration = PosterPaletteV2Specification.configuration
        let sampleCount = 10_000
        var observed = Array(repeating: 0, count: 12)
        for index in 0..<sampleCount {
            let palette = PosterPalette.mutedPalette(
                title: "Synthetic exhibition title \(index)",
                seed: index &* 7_919,
                paletteVersion: .v2
            )
            let hue = try XCTUnwrap(palette.hueDegrees)
            let layer = try XCTUnwrap(palette.layer)
            XCTAssertFalse(configuration.containsExcludedHue(hue, for: layer))
            observed[min(11, Int(hue / 30))] += 1
        }

        func allowedLength(
            in bin: ClosedRange<Double>,
            layer: PosterPaletteLayer
        ) -> Double {
            configuration.allowedHueArcs(for: layer).reduce(0) { partial, arc in
                partial + max(
                    0,
                    min(bin.upperBound, arc.upperBound) - max(bin.lowerBound, arc.lowerBound)
                )
            }
        }

        var chiSquare = 0.0
        for binIndex in 0..<12 {
            let bin = Double(binIndex * 30)...Double((binIndex + 1) * 30)
            let probability = configuration.bands.reduce(0.0) { partial, band in
                partial
                    + Double(band.weight) / Double(configuration.totalWeight)
                    * allowedLength(in: bin, layer: band.layer)
                    / configuration.totalAllowedHueDegrees(for: band.layer)
            }
            let expected = Double(sampleCount) * probability
            if expected > 0 {
                let difference = Double(observed[binIndex]) - expected
                chiSquare += difference * difference / expected
                XCTAssertLessThanOrEqual(
                    abs(difference),
                    max(30, expected * 0.16),
                    "30° bin \(binIndex) exceeded tolerance"
                )
            } else {
                XCTAssertEqual(observed[binIndex], 0)
            }
        }
        // df=11, p=0.001 critical value ≈31.264.
        XCTAssertLessThan(chiSquare, 31.264, "chi-square \(chiSquare)")
    }

    func testAlignmentDistributionTracksThe550PosterReference() {
        let languages: [PosterLanguage] = [
            .chinese, .japanese, .korean, .thai, .english, .spanish,
            .arabic, .swedish, .norwegian, .chineseEnglish, .japaneseEnglish,
        ]
        var counts: [PosterTitleAlignment: Int] = [.leading: 0, .center: 0, .trailing: 0]
        let perLanguage = 1_200
        for language in languages {
            for index in 0..<perLanguage {
                let plan = engine.plan(
                    title: alignmentFixture(language: language, index: index),
                    language: language,
                    seed: index &* 104_729
                )
                counts[plan.alignment, default: 0] += 1
            }
        }
        let total = Double(perLanguage * languages.count)
        let reference: [PosterTitleAlignment: Double] = [
            .center: 306.0 / 550.0,
            .leading: 147.0 / 550.0,
            .trailing: 97.0 / 550.0,
        ]
        for alignment in [PosterTitleAlignment.center, .leading, .trailing] {
            XCTAssertEqual(
                Double(counts[alignment, default: 0]) / total,
                reference[alignment]!,
                accuracy: 0.035,
                alignment.rawValue
            )
        }
    }

    private func alignmentFixture(language: PosterLanguage, index: Int) -> String {
        switch language {
        case .chinese: "城市之聲 \(index)"
        case .japanese: "境界の光 \(index)"
        case .korean: "기억 시간 \(index)"
        case .thai: "ศิลปะ เวลา \(index)"
        case .spanish: "Forma memoria \(index)"
        case .arabic: "أصداء المكان \(index)"
        case .swedish: "Ljus minne \(index)"
        case .norwegian: "Lys minne \(index)"
        case .chineseEnglish: "城市 City 聲音 Sound \(index)"
        case .japaneseEnglish: "境界 Border 光 Light \(index)"
        default: "Form memory \(index)"
        }
    }

    func testUnsignedHashExtractionHandlesSeedsBeyondInt32() throws {
        let largeSeeds = [
            Int(Int32.max) + 1,
            Int(UInt32.max),
            Int(UInt32.max) + 7_919,
            Int.max - 7_919,
        ]
        for seed in largeSeeds {
            let first = PosterPalette.mutedPalette(
                title: "Large unsigned seed",
                seed: seed,
                paletteVersion: .v2
            )
            let second = PosterPalette.mutedPalette(
                title: "Large unsigned seed",
                seed: seed,
                paletteVersion: .v2
            )
            XCTAssertEqual(first, second)
            XCTAssertNotNil(first.layer)
            XCTAssertNotNil(first.backgroundHSB)
        }

        let sourceRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/ExhibitionPosterLayout")
        for file in ["PosterPalette.swift", "PosterDecoration.swift"] {
            let source = try String(contentsOf: sourceRoot.appendingPathComponent(file), encoding: .utf8)
            XCTAssertFalse(source.contains(" >> "), "signed-looking shift in \(file)")
        }
    }

    func testDeepLayerAlwaysUsesLightInkAndConverges() throws {
        var deepPalette: PosterPalette?
        for seed in 0..<1_000 where deepPalette == nil {
            let candidate = PosterPalette.mutedPalette(
                title: "Deep layer ink",
                seed: seed,
                paletteVersion: .v2
            )
            if candidate.layer == .deep { deepPalette = candidate }
        }
        let palette = try XCTUnwrap(deepPalette)
        XCTAssertEqual(palette.inkMode, .light)
        XCTAssertEqual(try XCTUnwrap(palette.titleHSB).brightness, 0.93, accuracy: 0.08)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(palette.titleContrastRatio), 3.0)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(palette.metadataContrastRatio), 4.5)
    }

    func testPresentationCollisionResolverStopsAfterAtMostThreeRerolls() {
        let repeated = Array(
            repeating: PosterPresentationPaletteInput(title: "Same adjacent cover", seed: 11),
            count: 20
        )
        let results = PosterPresentationPaletteResolver.resolve(repeated, paletteVersion: .v2)
        XCTAssertEqual(results.count, repeated.count)
        for result in results {
            XCTAssertLessThanOrEqual(
                result.rerollCount,
                PosterPresentationPaletteResolver.maximumRerollCount
            )
            XCTAssertEqual(
                result.paletteSeed,
                result.input.seed &+ result.rerollCount &* PosterPresentationPaletteResolver.rerollStride
            )
        }
        for pair in zip(results, results.dropFirst()) where pair.1.rerollCount < 3 {
            XCTAssertFalse(
                PosterPresentationPaletteResolver.collides(pair.1.palette, with: pair.0.palette)
            )
        }
    }

    func testV2DecorationAlwaysHasTextureAndSelectionIsSeedIndependent() {
        var reachedPatterns = Set<PosterPattern>()
        for index in 0..<2_000 {
            let title = "Required texture \(index)"
            let first = PosterDecorationPlan.generate(title: title, seed: 1, paletteVersion: .v2)
            let rerolled = PosterDecorationPlan.generate(title: title, seed: 9_999, paletteVersion: .v2)
            XCTAssertNotEqual(first.motif, .none)
            XCTAssertNotEqual(first.pattern, .none)
            XCTAssertEqual(first.motif, rerolled.motif)
            XCTAssertEqual(first.pattern, rerolled.pattern)
            reachedPatterns.insert(first.pattern)
        }
        XCTAssertEqual(reachedPatterns, Set([.dotGrid, .parallelLines, .concentricRings]))
    }

    func testV1PaletteGoldenOutputNeverChanges() throws {
        let palette = PosterPalette.mutedPalette(
            title: "流動的邊界 Future Archive 2026",
            seed: 240_917,
            paletteVersion: .v1
        )
        let background = try XCTUnwrap(palette.backgroundOKLCH)
        let title = try XCTUnwrap(palette.titleOKLCH)
        XCTAssertEqual(background.lightness, 0.693_988_466_582_717, accuracy: 1e-12)
        XCTAssertEqual(background.chroma, 0.061_483_059_197_463, accuracy: 1e-12)
        XCTAssertEqual(background.hueDegrees, 176.733_312_848_312_352, accuracy: 1e-10)
        XCTAssertEqual(title.lightness, 0.198_686_674_912_563, accuracy: 1e-12)
        XCTAssertEqual(title.chroma, 0.030_606_002_682_631, accuracy: 1e-12)
        XCTAssertEqual(title.hueDegrees, 176.733_323_074_985_890, accuracy: 1e-10)
        XCTAssertEqual(try XCTUnwrap(palette.anchorHueDegrees), 176, accuracy: 1e-12)
        XCTAssertEqual(palette.inkMode, .dark)
        XCTAssertEqual(palette.paletteVersion, .v1)
        XCTAssertEqual(palette.scheme, .morandiV2)
    }

    func testV2ReferenceColorsMeasureToDeclaredOKLCHValues() throws {
        let sage = try XCTUnwrap(PosterPalette.measuredOKLCH(hex: PosterPalette.referenceSageHex))
        let blue = try XCTUnwrap(PosterPalette.measuredOKLCH(hex: PosterPalette.referenceBlueHex))
        XCTAssertEqual(sage.lightness, PosterPalette.referenceSageOKLCH.lightness, accuracy: 0.000_001)
        XCTAssertEqual(sage.chroma, PosterPalette.referenceSageOKLCH.chroma, accuracy: 0.000_001)
        XCTAssertEqual(sage.hueDegrees, PosterPalette.referenceSageOKLCH.hueDegrees, accuracy: 0.000_01)
        XCTAssertEqual(blue.lightness, PosterPalette.referenceBlueOKLCH.lightness, accuracy: 0.000_001)
        XCTAssertEqual(blue.chroma, PosterPalette.referenceBlueOKLCH.chroma, accuracy: 0.000_001)
        XCTAssertEqual(blue.hueDegrees, PosterPalette.referenceBlueOKLCH.hueDegrees, accuracy: 0.000_01)
    }

    func testV2ComparisonSchemesAreDeterministicAndStayInsideTheirBands() throws {
        let schemes: [(PosterPaletteScheme, ClosedRange<Double>)] = [
            (.neutralLowChroma, PosterPalette.neutralLowChromaRange),
            (.neutralHighChroma, PosterPalette.neutralHighChromaRange),
            (.morandiV2, PosterPalette.v2MorandiChromaRange),
        ]
        for (scheme, chromaRange) in schemes {
            for seed in 0..<500 {
                let title = "V2 deterministic \(seed)"
                let first = PosterPalette.comparisonPalette(title: title, seed: seed, scheme: scheme)
                let second = PosterPalette.comparisonPalette(title: title, seed: seed, scheme: scheme)
                XCTAssertEqual(first, second)
                let background = try XCTUnwrap(first.backgroundOKLCH)
                XCTAssertTrue(PosterPalette.v2BackgroundLightnessRange.contains(background.lightness))
                XCTAssertTrue(chromaRange.contains(background.chroma))
                XCTAssertEqual(
                    first.inkMode,
                    background.lightness < PosterPalette.inkSwitchLightnessThreshold ? .light : .dark
                )
                XCTAssertGreaterThanOrEqual(try XCTUnwrap(first.titleContrastRatio), 3)
                XCTAssertGreaterThanOrEqual(try XCTUnwrap(first.metadataContrastRatio), 4.5)
            }
        }
    }

    func testV2HueStudyUsesNewExclusionInsteadOfLegacyInterval() throws {
        var reachedAnchors = Set<Double>()
        var enteredLegacyInterval = false
        for seed in 0..<5_000 {
            let palette = PosterPalette.comparisonPalette(
                title: "V2 hue coverage",
                seed: seed,
                scheme: .morandiV2
            )
            let hue = try XCTUnwrap(palette.hueDegrees)
            let anchor = try XCTUnwrap(palette.anchorHueDegrees)
            reachedAnchors.insert(anchor)
            XCTAssertLessThanOrEqual(circularHueDistance(hue, anchor), 12.000_001)
            XCTAssertFalse(PosterPalette.v2ExcludedHueRanges.contains { $0.contains(hue) })
            if (50...130).contains(hue) { enteredLegacyInterval = true }
        }
        XCTAssertEqual(reachedAnchors, Set(PosterPalette.v2HueAnchorDegrees))
        XCTAssertTrue(enteredLegacyInterval, "v2 must not silently retain the obsolete 50–130° exclusion")
        XCTAssertTrue((50...130).contains(112))
        XCTAssertFalse(PosterPalette.v2ExcludedHueRanges.contains { $0.contains(PosterPalette.referenceSageOKLCH.hueDegrees) })
    }

    func testDeepBackgroundTitleConvergesByLightening() throws {
        let requested = PosterOKLCH(lightness: 0.62, chroma: 0.012, hueDegrees: 246.6)
        let palette = PosterPalette.paletteForConvergenceTest(
            background: PosterOKLCH(lightness: 0.50, chroma: 0.08, hueDegrees: 246.6),
            requestedTitle: requested,
            inkMode: .light
        )
        XCTAssertEqual(palette.inkMode, .light)
        XCTAssertGreaterThan(try XCTUnwrap(palette.titleOKLCH).lightness, requested.lightness)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(palette.titleContrastRatio), 3)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(palette.metadataContrastRatio), 4.5)
    }

    func testLightBackgroundTitleConvergesByDarkening() throws {
        let requested = PosterOKLCH(lightness: 0.75, chroma: 0.04, hueDegrees: 142.9)
        let palette = PosterPalette.paletteForConvergenceTest(
            background: PosterOKLCH(lightness: 0.82, chroma: 0.04, hueDegrees: 142.9),
            requestedTitle: requested,
            inkMode: .dark
        )
        XCTAssertEqual(palette.inkMode, .dark)
        XCTAssertLessThan(try XCTUnwrap(palette.titleOKLCH).lightness, requested.lightness)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(palette.titleContrastRatio), 3)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(palette.metadataContrastRatio), 4.5)
    }

    func testV2DecorationProfilesRespectDeepAndLightBackgroundBounds() throws {
        var reachedModes = Set<PosterInkMode>()
        for seed in 0..<2_000 {
            let title = "V2 decoration \(seed)"
            let palette = PosterPalette.comparisonPalette(
                title: title,
                seed: seed,
                scheme: .morandiV2
            )
            let plan = PosterDecorationPlan.generate(title: title, seed: seed)
            guard plan.motif != .none else { continue }
            reachedModes.insert(palette.inkMode)
            let resolved = palette.resolvedDecorationOpacities(
                motif: plan.motifOpacity,
                pattern: plan.patternOpacity
            )
            let combinedContrast = try XCTUnwrap(
                palette.decorationContrastRatio(opacity: resolved.combined)
            )
            XCTAssertGreaterThanOrEqual(
                combinedContrast,
                palette.decorationContrastFloor - 0.000_001
            )
            XCTAssertLessThanOrEqual(
                combinedContrast,
                try XCTUnwrap(palette.decorationContrastLimit) + 0.000_001
            )
            XCTAssertEqual(palette.bandColor, palette.titleColor)
            XCTAssertEqual(palette.bandTextColor, palette.background)
        }
        XCTAssertEqual(reachedModes, Set([.dark, .light]))
    }

    func testPaletteUsesAnchorJitterWithinTwelveDegreesAndClipsMuddyEdges() throws {
        var reachedAnchors = Set<Double>()
        var boundaryHueSamples: [Double: Set<Int>] = [45: [], 140: []]
        for seed in 0..<2_000 {
            let palette = PosterPalette.comparisonPalette(
                title: "Hue coverage",
                seed: seed,
                scheme: .pastelV1
            )
            let anchor = try XCTUnwrap(palette.anchorHueDegrees)
            let hue = try XCTUnwrap(palette.hueDegrees)
            reachedAnchors.insert(anchor)
            XCTAssertLessThanOrEqual(circularHueDistance(hue, anchor), 12.000_001)
            XCTAssertFalse((50...130).contains(hue), "muddy hue \(hue) from anchor \(anchor)")
            if anchor == 45 { XCTAssertLessThan(hue, 50) }
            if anchor == 140 { XCTAssertGreaterThan(hue, 130) }
            if boundaryHueSamples[anchor] != nil {
                boundaryHueSamples[anchor]?.insert(Int((hue * 100_000).rounded()))
            }
        }
        XCTAssertEqual(reachedAnchors, Set(PosterPalette.curatedHueDegrees))
        XCTAssertGreaterThan(boundaryHueSamples[45]?.count ?? 0, 100)
        XCTAssertGreaterThan(boundaryHueSamples[140]?.count ?? 0, 100)
    }

    func testMutedOKLCHValuesAreContinuousAndHSBSaturationStaysInsideGuardBand() throws {
        var saturationValues = Set<Int>()
        var lightnessValues = Set<Int>()
        var chromaValues = Set<Int>()
        for seed in 0..<300 {
            let palette = PosterPalette.comparisonPalette(
                title: "Continuous palette",
                seed: seed,
                scheme: .pastelV1
            )
            let hsb = try XCTUnwrap(palette.backgroundHSB)
            let oklch = try XCTUnwrap(palette.backgroundOKLCH)
            XCTAssertGreaterThan(hsb.saturation, PosterPalette.mutedBackgroundSaturationRange.lowerBound)
            XCTAssertLessThan(hsb.saturation, PosterPalette.mutedBackgroundSaturationRange.upperBound)
            XCTAssertGreaterThan(oklch.lightness, PosterPalette.mutedBackgroundLightnessRange.lowerBound)
            XCTAssertLessThan(oklch.lightness, PosterPalette.mutedBackgroundLightnessRange.upperBound)
            XCTAssertGreaterThan(oklch.chroma, PosterPalette.mutedBackgroundChromaRange.lowerBound)
            XCTAssertLessThan(oklch.chroma, PosterPalette.mutedBackgroundChromaRange.upperBound)
            saturationValues.insert(Int((hsb.saturation * 100_000).rounded()))
            lightnessValues.insert(Int((oklch.lightness * 100_000).rounded()))
            chromaValues.insert(Int((oklch.chroma * 100_000).rounded()))
        }
        XCTAssertGreaterThan(saturationValues.count, 250)
        XCTAssertGreaterThan(lightnessValues.count, 200)
        XCTAssertGreaterThan(chromaValues.count, 200)
    }

    func testOKLCHBackgroundsHaveNearUniformGrayscaleLuminance() throws {
        var luminances: [Double] = []
        for seed in 0..<2_000 {
            let palette = PosterPalette.comparisonPalette(
                title: "Grayscale balance",
                seed: seed,
                scheme: .pastelV1
            )
            luminances.append(try XCTUnwrap(palette.backgroundRelativeLuminance))
        }
        let minimum = try XCTUnwrap(luminances.min())
        let maximum = try XCTUnwrap(luminances.max())
        XCTAssertLessThanOrEqual(maximum - minimum, 0.04)
    }

    func testDecorationPlanIsDeterministicAndWithinDeclaredRanges() {
        for seed in 0..<500 {
            let first = PosterDecorationPlan.generate(title: "Deterministic motif", seed: seed)
            let second = PosterDecorationPlan.generate(title: "Deterministic motif", seed: seed)
            XCTAssertEqual(first, second)
            XCTAssertTrue(PosterDecorationPlan.sizeScaleRange.contains(first.sizeScale))
            XCTAssertTrue(PosterDecorationPlan.positionRange.contains(first.positionX))
            XCTAssertTrue(PosterDecorationPlan.positionRange.contains(first.positionY))
            XCTAssertTrue(PosterDecorationPlan.rotationRange.contains(first.rotationDegrees))
            if first.motif == .none {
                XCTAssertEqual(first.pattern, .none)
                XCTAssertEqual(first.motifOpacity, 0)
                XCTAssertEqual(first.patternOpacity, 0)
            } else {
                XCTAssertTrue(PosterDecorationPlan.motifOpacityRange.contains(first.motifOpacity))
                XCTAssertLessThanOrEqual(first.patternOpacity, PosterPalette.maximumPatternOpacity)
            }
        }
    }

    func testAllMotifsAndPatternsAreReachableByHash() {
        var motifs = Set<PosterMotif>()
        var patterns = Set<PosterPattern>()
        for seed in 0..<5_000 {
            let plan = PosterDecorationPlan.generate(
                title: "Motif coverage",
                seed: seed,
                paletteVersion: .v1
            )
            motifs.insert(plan.motif)
            patterns.insert(plan.pattern)
            if motifs.count == PosterMotif.allCases.count,
               patterns.count == PosterPattern.allCases.count {
                break
            }
        }
        XCTAssertEqual(motifs, Set(PosterMotif.allCases))
        XCTAssertEqual(patterns, Set(PosterPattern.allCases))
    }

    func testEveryValidMotifPatternPairIsReachable() {
        var required = Set(["none/none"])
        for motif in PosterMotif.allCases where motif != .none {
            for pattern in PosterPattern.allCases {
                required.insert("\(motif.rawValue)/\(pattern.rawValue)")
            }
        }
        var reached = Set<String>()
        for seed in 0..<20_000 {
            let plan = PosterDecorationPlan.generate(
                title: "Motif pattern pairs",
                seed: seed,
                paletteVersion: .v1
            )
            reached.insert("\(plan.motif.rawValue)/\(plan.pattern.rawValue)")
            if reached.isSuperset(of: required) { break }
        }
        XCTAssertEqual(reached, required)
    }

    func testTitleOverlapHalvesMotifAndPatternOpacity() {
        let plan = PosterDecorationPlan(
            motif: .circle,
            pattern: .dotGrid,
            sizeScale: 0.8,
            positionX: 0.5,
            positionY: 0.5,
            rotationDegrees: 0,
            motifOpacity: 0.20,
            patternOpacity: 0.12
        )
        let clear = plan.overlapAdjustedOpacities(overlapsTitle: false)
        let overlap = plan.overlapAdjustedOpacities(overlapsTitle: true)
        XCTAssertEqual(overlap.motif, clear.motif * 0.5, accuracy: 0.000_001)
        XCTAssertEqual(overlap.pattern, clear.pattern * 0.5, accuracy: 0.000_001)
        XCTAssertTrue(plan.overlapsTitle(
            layout: .monumental,
            variation: 0,
            aspectRatio: .portraitTwoToThree
        ))
    }

    func testDecorationColorUsesSameOKLCHHueAndOneLightnessStepDarker() throws {
        for seed in 0..<100 {
            let palette = PosterPalette.comparisonPalette(
                title: "Decoration tone",
                seed: seed,
                scheme: .pastelV1
            )
            let background = try XCTUnwrap(palette.backgroundOKLCH)
            let decoration = try XCTUnwrap(palette.decorationOKLCH)
            XCTAssertEqual(
                circularHueDistance(background.hueDegrees, decoration.hueDegrees),
                0,
                accuracy: 0.000_1
            )
            XCTAssertEqual(
                background.lightness - decoration.lightness,
                PosterPalette.decorationLightnessStep,
                accuracy: 0.000_01
            )
        }
    }

    func testDecorationContrastNeverExceedsOneHalfOfTitleContrast() throws {
        for seed in 0..<1_000 {
            let title = "Decoration contrast \(seed)"
            let palette = PosterPalette.comparisonPalette(
                title: title,
                seed: seed,
                scheme: .pastelV1
            )
            let plan = PosterDecorationPlan.generate(title: title, seed: seed)
            for overlaps in [false, true] {
                let adjusted = plan.overlapAdjustedOpacities(overlapsTitle: overlaps)
                let resolved = palette.resolvedDecorationOpacities(
                    motif: adjusted.motif,
                    pattern: adjusted.pattern
                )
                XCTAssertLessThanOrEqual(resolved.pattern, 0.15 + 0.000_001)
                let limit = try XCTUnwrap(palette.decorationContrastLimit)
                XCTAssertLessThanOrEqual(
                    try XCTUnwrap(palette.decorationContrastRatio(opacity: resolved.motif)),
                    limit + 0.000_001
                )
                XCTAssertLessThanOrEqual(
                    try XCTUnwrap(palette.decorationContrastRatio(opacity: resolved.pattern)),
                    limit + 0.000_001
                )
                XCTAssertLessThanOrEqual(
                    try XCTUnwrap(palette.decorationContrastRatio(opacity: resolved.combined)),
                    limit + 0.000_001
                )
            }
        }
    }

    func testNonNoneDecorationContrastMeetsPerceptibleFloor() throws {
        var checked = 0
        for seed in 0..<1_000 {
            let title = "Decoration floor \(seed)"
            let palette = PosterPalette.comparisonPalette(
                title: title,
                seed: seed,
                scheme: .pastelV1
            )
            let plan = PosterDecorationPlan.generate(title: title, seed: seed)
            guard plan.motif != .none else { continue }
            for overlaps in [false, true] {
                let adjusted = plan.overlapAdjustedOpacities(overlapsTitle: overlaps)
                let resolved = palette.resolvedDecorationOpacities(
                    motif: adjusted.motif,
                    pattern: adjusted.pattern
                )
                XCTAssertGreaterThanOrEqual(
                    try XCTUnwrap(palette.decorationContrastRatio(opacity: resolved.combined)),
                    PosterPalette.minimumDecorationContrastRatio - 0.000_001
                )
                checked += 1
            }
        }
        XCTAssertGreaterThan(checked, 1_000)
    }

    func testAllCuratedHuesConvergeAtMutedRangeExtremes() throws {
        let saturationPairs = [(0.10, 0.30), (0.10, 0.40), (0.25, 0.30), (0.25, 0.40)]
        let brightnessPairs = [(0.84, 0.15), (0.84, 0.25), (0.92, 0.15), (0.92, 0.25)]
        for hue in PosterPalette.curatedHueDegrees {
            for (backgroundSaturation, titleSaturation) in saturationPairs {
                for (backgroundBrightness, titleBrightness) in brightnessPairs {
                    let palette = PosterPalette.paletteForExtremes(
                        hueDegrees: hue,
                        backgroundSaturation: backgroundSaturation,
                        backgroundBrightness: backgroundBrightness,
                        titleSaturation: titleSaturation,
                        titleBrightness: titleBrightness
                    )
                    XCTAssertGreaterThanOrEqual(
                        try XCTUnwrap(palette.titleContrastRatio),
                        3.0,
                        "title contrast failed at hue \(hue)"
                    )
                    XCTAssertGreaterThanOrEqual(
                        try XCTUnwrap(palette.metadataContrastRatio),
                        4.5,
                        "metadata contrast failed at hue \(hue)"
                    )
                    let decoration = palette.resolvedDecorationOpacities(motif: 1, pattern: 0.15)
                    XCTAssertLessThanOrEqual(
                        try XCTUnwrap(palette.decorationContrastRatio(opacity: decoration.combined)),
                        try XCTUnwrap(palette.decorationContrastLimit) + 0.000_001,
                        "decoration contrast failed at hue \(hue)"
                    )
                }
            }
        }
    }

    func testCuratedHueTableSkipsMuddyYellowGreenInterval() throws {
        XCTAssertFalse(PosterPalette.curatedHueDegrees.contains { (50...130).contains($0) })
        for seed in 0..<2_000 {
            let palette = PosterPalette.comparisonPalette(
                title: "Palette \(seed)",
                seed: seed,
                scheme: .pastelV1
            )
            let hue = try XCTUnwrap(palette.hueDegrees)
            XCTAssertFalse((50...130).contains(hue), "unexpected hue \(hue)")
        }
    }

    func testFourByThreeAspectRatioIsCallerSelectable() {
        XCTAssertEqual(
            PosterAspectRatio.landscapeFourToThree.value,
            4.0 / 3.0,
            accuracy: 0.000_001
        )
        XCTAssertEqual(
            PosterAspectRatio.portraitTwoToThree.value,
            2.0 / 3.0,
            accuracy: 0.000_001
        )
    }

    private func circularHueDistance(_ first: Double, _ second: Double) -> Double {
        let raw = abs(first - second).truncatingRemainder(dividingBy: 360)
        return min(raw, 360 - raw)
    }
}
