import Foundation
import NaturalLanguage

public enum PosterLanguage: String, CaseIterable, Codable, Sendable {
    case automatic
    case chinese
    case japanese
    case korean
    case thai
    case english
    case spanish
    case arabic
    case swedish
    case norwegian
    case chineseEnglish
    case japaneseEnglish

    public var isRightToLeft: Bool { self == .arabic }

    public var supportsVerticalTitle: Bool {
        switch self {
        case .chinese, .japanese, .chineseEnglish, .japaneseEnglish:
            true
        default:
            false
        }
    }
}

public enum PosterTitleLayout: String, CaseIterable, Codable, Sendable {
    case monumental
    case stacked
    case verticalColumns
    case splitGrid
    case edgeBand
    case bilingualCross
    case rightToLeftBlock
    case denseEditorial
}

public enum PosterTitleAlignment: String, Codable, Hashable, Sendable {
    case leading
    case center
    case trailing
}

public enum PosterTitleViewWrapping: String, Codable, Sendable {
    /// The layout engine owns every line boundary. SwiftUI must render one view per chunk.
    case plannedChunksOnly
    /// SwiftUI may add breaks at spaces inside an engine-produced chunk.
    case wordBoundaryWithinChunk
}

public struct PosterTitleFlowPolicy: Equatable, Codable, Sendable {
    public let wrapping: PosterTitleViewWrapping
    public let rendersPlannedChunksIndividually: Bool
    public let allowsTruncation: Bool
    public let singleLineMinimumScaleFactor: Double

    public init(
        wrapping: PosterTitleViewWrapping,
        rendersPlannedChunksIndividually: Bool = true,
        allowsTruncation: Bool = false,
        singleLineMinimumScaleFactor: Double = 0.30
    ) {
        self.wrapping = wrapping
        self.rendersPlannedChunksIndividually = rendersPlannedChunksIndividually
        self.allowsTruncation = allowsTruncation
        self.singleLineMinimumScaleFactor = singleLineMinimumScaleFactor
    }
}

public struct PosterLayoutPlan: Equatable, Codable, Sendable {
    public let language: PosterLanguage
    public let layout: PosterTitleLayout
    public let alignment: PosterTitleAlignment
    public let titleUnits: Int
    public let lineCount: Int
    public let chunks: [String]
    public let variation: Int

    public init(
        language: PosterLanguage,
        layout: PosterTitleLayout,
        alignment: PosterTitleAlignment,
        titleUnits: Int,
        lineCount: Int,
        chunks: [String],
        variation: Int
    ) {
        self.language = language
        self.layout = layout
        self.alignment = alignment
        self.titleUnits = titleUnits
        self.lineCount = lineCount
        self.chunks = chunks
        self.variation = variation
    }
}

public struct PosterBilingualSegments: Equatable, Sendable {
    public let cjk: String
    public let latin: String

    public init(cjk: String, latin: String) {
        self.cjk = cjk
        self.latin = latin
    }
}

public struct PosterVerticalToken: Equatable, Sendable {
    public let text: String
    public let isTateChuYoko: Bool

    public init(text: String, isTateChuYoko: Bool = false) {
        self.text = text
        self.isTateChuYoko = isTateChuYoko
    }
}

public struct PosterLayoutEngine: Sendable {
    /// At 4:3, denseEditorial's 0.12 × unit body size at the 0.30 scale floor is 2.7% of W.
    public static let minimumRenderedMainTitleWidthRatio = 0.027

    public init() {}

    /// View-level wrapping is a narrow opt-in. CJK and other tokenizer-sensitive scripts
    /// always keep the engine's chunk boundaries; only dense space-delimited copy may wrap.
    public static func titleFlowPolicy(
        layout: PosterTitleLayout,
        language: PosterLanguage,
        titleUnits: Int? = nil
    ) -> PosterTitleFlowPolicy {
        let explicitlySpaceDelimited = [
            PosterLanguage.english,
            .spanish,
            .arabic,
            .swedish,
            .norwegian,
        ].contains(language)
        let wrapping: PosterTitleViewWrapping = layout == .denseEditorial && explicitlySpaceDelimited
            ? .wordBoundaryWithinChunk
            : .plannedChunksOnly
        return PosterTitleFlowPolicy(
            wrapping: wrapping,
            singleLineMinimumScaleFactor: (titleUnits ?? 4) <= 3 ? 0.34 : 0.30
        )
    }

    public func plan(
        title: String,
        secondaryTitle: String? = nil,
        language requestedLanguage: PosterLanguage = .automatic,
        seed: Int = 0,
        paletteVersion: PosterPaletteVersion = .current,
        layoutOverride: PosterTitleLayout? = nil,
        alignmentOverride: PosterTitleAlignment? = nil
    ) -> PosterLayoutPlan {
        switch paletteVersion {
        case .v1, .v2:
            break
        }
        let normalized = Self.normalize(title)
        // An explicit language always wins; Natural Language is only an automatic-mode fallback.
        let language = requestedLanguage == .automatic
            ? Self.detectLanguage(in: normalized, secondaryTitle: secondaryTitle)
            : requestedLanguage
        let units = Self.titleUnits(normalized, language: language)
        let characters = normalized.filter { !$0.isWhitespace }.count
        let hash = Self.deterministicHash(title: normalized, seed: seed)
        let variation = Int(hash % 12)
        var layout = layoutOverride ?? chooseLayout(
            title: normalized,
            language: language,
            units: units,
            characters: characters,
            hasSecondaryTitle: !(secondaryTitle?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true),
            variation: variation
        )
        if layout == .verticalColumns,
           (!language.supportsVerticalTitle || !Self.isVerticalTitleSafe(normalized)) {
            layout = horizontalFallback(units: units, variation: variation)
        }
        if layout == .edgeBand,
           language.supportsVerticalTitle,
           !Self.isVerticalTitleSafe(normalized) {
            layout = .monumental
        }
        var requestedLineCount = preferredLineCount(layout: layout, units: units, language: language)
        var chunks = Self.balancedChunks(normalized, count: requestedLineCount, language: language)
        (layout, requestedLineCount, chunks) = capacityAdjustedLayout(
            title: normalized,
            language: language,
            units: units,
            layout: layout,
            requestedLineCount: requestedLineCount,
            chunks: chunks
        )
        let alignment: PosterTitleAlignment
        if let alignmentOverride {
            alignment = alignmentOverride
        } else if language.isRightToLeft {
            alignment = preferredAlignment(language: language, variation: variation)
        } else {
            alignment = preferredAlignment(language: language, variation: variation)
        }
        return PosterLayoutPlan(
            language: language,
            layout: layout,
            alignment: alignment,
            titleUnits: units,
            lineCount: chunks.count,
            chunks: chunks,
            variation: variation
        )
    }

    private func preferredAlignment(
        language: PosterLanguage,
        variation: Int
    ) -> PosterTitleAlignment {
        // Twelve slots mirror the per-language proportions observed in the 550-poster
        // LayoutRules sample. They preserve only the three existing alignment values.
        let slots: [PosterTitleAlignment]
        switch language {
        case .chinese, .chineseEnglish:
            slots = [.center, .leading, .trailing, .leading, .center, .leading,
                     .trailing, .center, .leading, .center, .leading, .trailing]
        case .japanese:
            slots = [.center, .leading, .center, .trailing, .leading, .center,
                     .leading, .center, .trailing, .leading, .center, .leading]
        case .japaneseEnglish:
            slots = [.center, .leading, .center, .center, .leading, .center,
                     .center, .leading, .center, .trailing, .center, .leading]
        case .korean:
            slots = [.center, .leading, .center, .center, .trailing, .center,
                     .leading, .center, .center, .trailing, .center, .leading]
        case .thai:
            slots = [.center, .center, .leading, .center, .trailing, .center,
                     .center, .leading, .center, .center, .leading, .center]
        case .english:
            slots = [.leading, .center, .trailing, .center, .leading, .center,
                     .trailing, .leading, .center, .trailing, .leading, .center]
        case .spanish:
            slots = [.center, .center, .leading, .center, .trailing, .center,
                     .center, .center, .leading, .center, .trailing, .center]
        case .arabic:
            // Logical `.trailing` is the existing right-aligned variant in RTL.
            slots = [.center, .center, .trailing, .center, .center, .trailing,
                     .center, .trailing, .center, .center, .trailing, .center]
        case .swedish:
            slots = [.center, .center, .center, .leading, .center, .center,
                     .center, .trailing, .center, .center, .center, .center]
        case .norwegian:
            slots = [.center, .center, .leading, .center, .trailing, .center,
                     .center, .center, .leading, .center, .trailing, .center]
        case .automatic:
            slots = [.center, .leading, .center, .trailing, .center, .leading,
                     .center, .center, .leading, .center, .trailing, .center]
        }
        return slots[variation % slots.count]
    }

    private func chooseLayout(
        title: String,
        language: PosterLanguage,
        units: Int,
        characters: Int,
        hasSecondaryTitle: Bool,
        variation: Int
    ) -> PosterTitleLayout {
        if language == .chineseEnglish || language == .japaneseEnglish || hasSecondaryTitle {
            return .bilingualCross
        }
        if language.isRightToLeft {
            return units > 9 ? .denseEditorial : .rightToLeftBlock
        }
        let latinLanguage = [.english, .spanish, .swedish, .norwegian].contains(language)
        if latinLanguage && (units >= 8 || (units >= 4 && characters >= 34)) {
            return .denseEditorial
        }
        if latinLanguage && units <= 2 {
            return variation % 4 == 0 ? .edgeBand : .monumental
        }
        if !latinLanguage && units <= 5 {
            return variation % 4 == 0 ? .edgeBand : .monumental
        }
        if language.supportsVerticalTitle,
           units <= 20,
           [1, 4, 7, 9].contains(variation),
           Self.isVerticalTitleSafe(title) {
            return .verticalColumns
        }
        return horizontalFallback(units: units, variation: variation)
    }

    private func horizontalFallback(units: Int, variation: Int) -> PosterTitleLayout {
        switch units {
        case 0...5:
            return variation % 4 == 0 ? .edgeBand : .monumental
        case 6...11:
            return variation.isMultiple(of: 3) ? .splitGrid : .stacked
        case 12...23:
            return variation.isMultiple(of: 2) ? .splitGrid : .stacked
        default:
            return .denseEditorial
        }
    }

    private func preferredLineCount(
        layout: PosterTitleLayout,
        units: Int,
        language: PosterLanguage
    ) -> Int {
        switch layout {
        case .monumental, .edgeBand, .rightToLeftBlock:
            return units > 8 ? 2 : 1
        case .verticalColumns:
            return min(4, max(2, Int(ceil(Double(units) / 6.0))))
        case .stacked, .bilingualCross:
            return min(4, max(2, Int(ceil(Double(units) / (language.supportsVerticalTitle ? 7.0 : 4.0)))))
        case .splitGrid:
            return min(4, max(2, Int(ceil(Double(units) / 4.0))))
        case .denseEditorial:
            return min(6, max(3, Int(ceil(Double(units) / 6.0))))
        }
    }

    private func capacityAdjustedLayout(
        title: String,
        language: PosterLanguage,
        units: Int,
        layout initialLayout: PosterTitleLayout,
        requestedLineCount initialLineCount: Int,
        chunks initialChunks: [String]
    ) -> (PosterTitleLayout, Int, [String]) {
        var layout = initialLayout
        var lineCount = initialLineCount
        var chunks = initialChunks

        // Dense editorial is the terminal high-capacity layout. Give space-delimited
        // copy roughly two tokenizer words per engine-owned row so SwiftUI wrapping
        // remains an exceptional safety valve instead of silently multiplying rows.
        if layout == .denseEditorial,
           [.english, .spanish, .arabic, .swedish, .norwegian].contains(language) {
            let tokenCount = Self.tokenizationUnits(in: title, language: language).count
            lineCount = max(
                lineCount,
                min(Self.maximumLineCount(for: layout), Int(ceil(Double(tokenCount) / 2.0)))
            )
            chunks = Self.balancedChunks(title, count: lineCount, language: language)
        }

        func increaseLinesToCapacity() {
            let maximum = Self.maximumLineCount(for: layout)
            while !Self.fitsScaleFloor(
                chunks: chunks,
                layout: layout,
                language: language,
                titleUnits: units
            ), lineCount < maximum {
                lineCount += 1
                chunks = Self.balancedChunks(title, count: lineCount, language: language)
            }
        }

        increaseLinesToCapacity()
        if !Self.fitsScaleFloor(
            chunks: chunks,
            layout: layout,
            language: language,
            titleUnits: units
        ), layout != .denseEditorial {
            layout = .denseEditorial
            lineCount = preferredLineCount(layout: layout, units: units, language: language)
            if [.english, .spanish, .arabic, .swedish, .norwegian].contains(language) {
                let tokenCount = Self.tokenizationUnits(in: title, language: language).count
                lineCount = max(
                    lineCount,
                    min(Self.maximumLineCount(for: layout), Int(ceil(Double(tokenCount) / 2.0)))
                )
            }
            chunks = Self.balancedChunks(title, count: lineCount, language: language)
            increaseLinesToCapacity()
        }
        return (layout, lineCount, chunks)
    }

    public static func estimatedRequiredScaleFactor(for plan: PosterLayoutPlan) -> Double {
        estimatedRequiredScaleFactor(
            chunks: plan.chunks,
            layout: plan.layout,
            language: plan.language,
            titleUnits: plan.titleUnits
        )
    }

    public static func minimumRenderedMainTitleFontWidthRatio(
        for plan: PosterLayoutPlan,
        aspectRatio: PosterAspectRatio
    ) -> Double {
        let unitToWidth = min(1, 1 / Double(aspectRatio.value))
        let minimumBaseRatio = plan.chunks.indices.map {
            baseFontUnitRatio(
                layout: plan.layout,
                index: $0,
                titleUnits: plan.titleUnits,
                lineCount: plan.lineCount
            )
        }.min() ?? baseFontUnitRatio(
            layout: plan.layout,
            index: 0,
            titleUnits: plan.titleUnits,
            lineCount: plan.lineCount
        )
        let policy = titleFlowPolicy(
            layout: plan.layout,
            language: plan.language,
            titleUnits: plan.titleUnits
        )
        let renderedScale = policy.wrapping == .wordBoundaryWithinChunk
            ? 1
            : max(policy.singleLineMinimumScaleFactor, estimatedRequiredScaleFactor(for: plan))
        return minimumBaseRatio * renderedScale * unitToWidth
    }

    private static func fitsScaleFloor(
        chunks: [String],
        layout: PosterTitleLayout,
        language: PosterLanguage,
        titleUnits: Int
    ) -> Bool {
        let floor = titleFlowPolicy(
            layout: layout,
            language: language,
            titleUnits: titleUnits
        ).singleLineMinimumScaleFactor
        return estimatedRequiredScaleFactor(
            chunks: chunks,
            layout: layout,
            language: language,
            titleUnits: titleUnits
        ) + 0.000_001 >= floor
    }

    private static func estimatedRequiredScaleFactor(
        chunks: [String],
        layout: PosterTitleLayout,
        language: PosterLanguage,
        titleUnits: Int
    ) -> Double {
        guard layout != .verticalColumns else { return 1 }
        let availableWidth = availableWidthFraction(layout: layout)
        let unitToWidth = 0.75 // 4:3 is the narrowest supported width relative to unit.
        let wordWrapping = titleFlowPolicy(
            layout: layout,
            language: language,
            titleUnits: titleUnits
        ).wrapping == .wordBoundaryWithinChunk
        var minimumScale = 1.0
        for (index, chunk) in chunks.enumerated() {
            let measuredText = wordWrapping
                ? chunk.split(whereSeparator: { $0.isWhitespace }).map(String.init).max {
                    estimatedAdvance($0, language: language) < estimatedAdvance($1, language: language)
                } ?? chunk
                : chunk
            let baseFont = baseFontUnitRatio(
                layout: layout,
                index: index,
                titleUnits: titleUnits,
                lineCount: chunks.count
            )
                * unitToWidth
            let width = max(0.000_001, baseFont * estimatedAdvance(measuredText, language: language))
            minimumScale = min(minimumScale, min(1, availableWidth / width))
        }
        return minimumScale
    }

    private static func estimatedAdvance(_ text: String, language: PosterLanguage) -> Double {
        text.reduce(0) { result, character in
            if character.isWhitespace { return result + 0.30 }
            switch language {
            case .chinese, .japanese, .chineseEnglish, .japaneseEnglish:
                return result + 1.0
            case .korean:
                return result + 0.92
            case .thai, .arabic:
                return result + 0.62
            default:
                if character.isUppercase { return result + 0.64 }
                if character.isLetter || character.isNumber { return result + 0.54 }
                return result + 0.34
            }
        }
    }

    private static func availableWidthFraction(layout: PosterTitleLayout) -> Double {
        switch layout {
        case .monumental: 0.88
        case .stacked: 0.84
        case .verticalColumns: 0.78
        case .splitGrid: 0.40
        case .edgeBand: 0.54
        case .bilingualCross: 0.76
        case .rightToLeftBlock, .denseEditorial: 0.82
        }
    }

    public static func baseFontUnitRatio(
        layout: PosterTitleLayout,
        index: Int,
        titleUnits: Int,
        lineCount: Int
    ) -> Double {
        switch layout {
        case .monumental: return titleUnits <= 3 ? 0.31 : 0.24
        case .stacked: return index == 0 ? 0.22 : 0.185
        case .verticalColumns: return index == 0 ? 0.17 : 0.145
        case .splitGrid: return 0.14
        case .edgeBand: return 0.18
        case .bilingualCross: return 0.22
        case .rightToLeftBlock: return 0.21
        case .denseEditorial:
            // The ratio is shared with the SwiftUI renderer. At the 12-row ceiling,
            // the body remains 3.125% of a 4:3 canvas width before any width scaling.
            let body = min(0.12, max(0.041_667, 0.50 / Double(max(1, lineCount))))
            return index == 0 ? min(0.145, body * 1.15) : body
        }
    }

    private static func maximumLineCount(for layout: PosterTitleLayout) -> Int {
        switch layout {
        case .monumental: 3
        case .edgeBand: 2
        case .verticalColumns: 4
        case .stacked: 5
        case .splitGrid, .bilingualCross: 6
        case .rightToLeftBlock: 4
        case .denseEditorial: 12
        }
    }

    public static func detectLanguage(
        in title: String,
        secondaryTitle: String? = nil
    ) -> PosterLanguage {
        let combined = title + " " + (secondaryTitle ?? "")
        let counts = scriptCounts(in: combined)
        if counts.arabic > 0 { return .arabic }
        if counts.thai > 0 { return .thai }
        if counts.hangul > 0 { return .korean }
        if counts.kana > 0 { return counts.latin > 2 ? .japaneseEnglish : .japanese }
        if counts.han > 0 {
            let cjkOnly = String(combined.filter { isHan($0) || isKana($0) })
            let recognized = recognizedCJKLanguage(in: cjkOnly)
            if counts.latin > 2 {
                return recognized == .japanese ? .japaneseEnglish : .chineseEnglish
            }
            return recognized == .japanese ? .japanese : .chinese
        }
        return .english
    }

    private static func recognizedCJKLanguage(in value: String) -> PosterLanguage? {
        guard !value.isEmpty else { return nil }
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(value)
        switch recognizer.dominantLanguage {
        case .japanese:
            return .japanese
        case .traditionalChinese, .simplifiedChinese:
            return .chinese
        default:
            return nil
        }
    }

    public static func titleUnits(_ title: String, language: PosterLanguage) -> Int {
        let normalized = normalize(title)
        switch language {
        case .english, .spanish, .swedish, .norwegian, .arabic:
            return max(1, normalized.split(whereSeparator: { $0.isWhitespace }).count)
        default:
            return max(1, normalized.filter { !$0.isWhitespace }.count)
        }
    }

    public static func balancedChunks(
        _ title: String,
        count requestedCount: Int,
        language: PosterLanguage
    ) -> [String] {
        let normalized = normalize(title)
        let count = max(1, requestedCount)
        let cjkLanguage = [.chinese, .japanese, .chineseEnglish, .japaneseEnglish].contains(language)
        var words = tokenizationUnits(in: normalized, language: language)
        if cjkLanguage { words = semanticCJKTokens(words, language: language) }

        let wordBased = cjkLanguage || language == .thai || language == .english
            || language == .spanish || language == .swedish || language == .norwegian
            || language == .arabic || language == .korean
        if wordBased, words.count > 1 {
            let characterCount = words.joined().count
            var balancedCount = min(count, words.count)
            if cjkLanguage {
                // Multiple CJK chunks must each have room for at least two graphemes. A
                // tokenizer-declared indivisible word remains intact (see 山鳴谷應).
                balancedCount = min(balancedCount, max(1, characterCount / 2))
                if characterCount == 4 { balancedCount = min(2, words.count) }
            }
            return balanceWords(
                words,
                count: balancedCount,
                separator: (cjkLanguage || language == .thai) ? "" : " ",
                language: language
            )
        }
        if cjkLanguage, let word = words.first, !word.isEmpty {
            // A tokenizer-declared single word stays intact instead of being cut by character count.
            return [word]
        }
        let characters = Array(normalized.filter { !$0.isWhitespace })
        guard !characters.isEmpty else { return [""] }
        let actualCount = min(count, max(1, characters.count / 2))
        let baseSize = characters.count / actualCount
        let remainder = characters.count % actualCount
        var start = 0
        return (0..<actualCount).map { index in
            let size = baseSize + (index < remainder ? 1 : 0)
            defer { start += size }
            return String(characters[start..<(start + size)])
        }
    }

    public static func tokenizationUnits(
        in title: String,
        language: PosterLanguage
    ) -> [String] {
        let normalized = normalize(title)
        let cjkLanguage = [.chinese, .japanese, .chineseEnglish, .japaneseEnglish].contains(language)
        if language == .thai {
            return tokenizedWords(in: normalized, language: .thai, preserveGaps: false)
        }
        if cjkLanguage {
            let tokenizerLanguage: NLLanguage = [.japanese, .japaneseEnglish].contains(language)
                ? .japanese
                : .traditionalChinese
            return tokenizedWords(
                in: normalized,
                language: tokenizerLanguage,
                preserveGaps: true
            )
        }
        return normalized.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    public static func chunksRespectTokenBoundaries(
        title: String,
        language: PosterLanguage,
        chunks: [String]
    ) -> Bool {
        let units = tokenizationUnits(in: title, language: language)
        guard !units.isEmpty, !chunks.isEmpty else { return units.isEmpty && chunks.isEmpty }
        let cjkLanguage = [.chinese, .japanese, .chineseEnglish, .japaneseEnglish].contains(language)
        let separator = cjkLanguage || language == .thai ? "" : " "
        var unitIndex = 0
        for chunk in chunks {
            var candidate = ""
            while unitIndex < units.count {
                if !candidate.isEmpty { candidate += separator }
                candidate += units[unitIndex]
                unitIndex += 1
                if candidate == chunk { break }
                guard chunk.hasPrefix(candidate) else { return false }
            }
            guard candidate == chunk else { return false }
        }
        return unitIndex == units.count
    }

    private static func balanceWords(
        _ words: [String],
        count: Int,
        separator: String = " ",
        language: PosterLanguage? = nil
    ) -> [String] {
        let lineCount = min(max(1, count), words.count)
        let totalLength = words.reduce(0) { $0 + $1.count }
            + max(0, words.count - 1) * separator.count
        let targetLength = Double(totalLength) / Double(lineCount)
        var prefixLengths = Array(repeating: 0, count: words.count + 1)
        for index in words.indices {
            prefixLengths[index + 1] = prefixLengths[index] + words[index].count
        }
        func length(from start: Int, to end: Int) -> Int {
            prefixLengths[end] - prefixLengths[start]
                + max(0, end - start - 1) * separator.count
        }

        var costs = Array(
            repeating: Array(repeating: Double.infinity, count: words.count + 1),
            count: lineCount + 1
        )
        var previous = Array(
            repeating: Array(repeating: -1, count: words.count + 1),
            count: lineCount + 1
        )
        costs[0][0] = 0
        for lines in 1...lineCount {
            for end in lines...words.count {
                for start in (lines - 1)..<end where costs[lines - 1][start].isFinite {
                    let deviation = Double(length(from: start, to: end)) - targetLength
                    let visibleLength = words[start..<end].joined().count
                    let orphanPenalty = visibleLength == 1 && words.joined().count > 1
                        ? 1_000_000.0
                        : 0
                    let semanticPenalty = boundaryPenalty(
                        after: end,
                        words: words,
                        language: language
                    )
                    let candidate = costs[lines - 1][start]
                        + deviation * deviation
                        + orphanPenalty
                        + semanticPenalty
                    if candidate < costs[lines][end] {
                        costs[lines][end] = candidate
                        previous[lines][end] = start
                    }
                }
            }
        }

        var ranges: [Range<Int>] = []
        var end = words.count
        for lines in stride(from: lineCount, through: 1, by: -1) {
            let start = previous[lines][end]
            guard start >= 0 else { return [words.joined(separator: separator)] }
            ranges.append(start..<end)
            end = start
        }
        let chunks = ranges.reversed().map { range in
            words[range].joined(separator: separator)
        }
        if lineCount > 1,
           chunks.contains(where: { $0.filter { !$0.isWhitespace }.count == 1 }) {
            return balanceWords(
                words,
                count: lineCount - 1,
                separator: separator,
                language: language
            )
        }
        return chunks
    }

    private static func boundaryPenalty(
        after end: Int,
        words: [String],
        language: PosterLanguage?
    ) -> Double {
        guard end < words.count, let language else { return 0 }
        let next = words[end]
        let previous = words[end - 1]
        if [.chinese, .chineseEnglish].contains(language) {
            let forwardConnectors: Set<String> = ["之", "的", "與", "和", "及"]
            return forwardConnectors.contains(previous) ? 10_000 : 0
        }
        if [.japanese, .japaneseEnglish].contains(language) {
            let backwardParticles: Set<String> = ["の", "と", "へ", "より"]
            // This is a preference, not a hard rule: orphan avoidance is 1,000,000.
            return backwardParticles.contains(next) ? 250 : 0
        }
        return 0
    }

    private static func tokenizedWords(
        in value: String,
        language: NLLanguage,
        preserveGaps: Bool
    ) -> [String] {
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.setLanguage(language)
        tokenizer.string = value
        let ranges = tokenizer.tokens(for: value.startIndex..<value.endIndex)
        guard !ranges.isEmpty else {
            let fallback = value.filter { !$0.isWhitespace }
            return fallback.isEmpty ? [] : [String(fallback)]
        }
        guard preserveGaps else {
            return ranges.map { String(value[$0]) }
        }

        var words: [String] = []
        var cursor = value.startIndex
        var leadingGap = ""
        for range in ranges {
            let gap = String(value[cursor..<range.lowerBound]).filter { !$0.isWhitespace }
            if !gap.isEmpty {
                if words.isEmpty {
                    leadingGap += gap
                } else {
                    words[words.count - 1] += gap
                }
            }
            words.append(leadingGap + String(value[range]))
            leadingGap = ""
            cursor = range.upperBound
        }
        let trailing = String(value[cursor..<value.endIndex]).filter { !$0.isWhitespace }
        if !trailing.isEmpty, !words.isEmpty {
            words[words.count - 1] += trailing
        }
        return words.filter { !$0.isEmpty }
    }

    private static func semanticCJKTokens(
        _ words: [String],
        language: PosterLanguage
    ) -> [String] {
        let forwardChineseConnectors: Set<String> = ["之", "的", "與", "和", "及"]
        let prefixTokens: Set<String> = ["未", "不", "無", "非", "第"]
        var output: [String] = []
        var index = 0
        while index < words.count {
            let word = words[index]
            if isShortASCIIInteger(word), !output.isEmpty {
                output[output.count - 1] += word
            } else if [.chinese, .chineseEnglish].contains(language),
                      forwardChineseConnectors.contains(word),
                      index + 1 < words.count {
                output.append(word + words[index + 1])
                index += 1
            } else if prefixTokens.contains(word), index + 1 < words.count {
                output.append(word + words[index + 1])
                index += 1
            } else {
                output.append(word)
            }
            index += 1
        }
        return output
    }

    private static func isShortASCIIInteger(_ value: String) -> Bool {
        (1...2).contains(value.count)
            && value.unicodeScalars.allSatisfy { (0x30...0x39).contains($0.value) }
    }

    public static func bilingualSegments(in value: String) -> PosterBilingualSegments {
        let normalized = normalize(value)
        var cjk = ""
        var latin = ""
        var active: ScriptKind?
        for character in normalized {
            let kind = scriptKind(for: character)
            switch kind {
            case .cjk:
                cjk.append(character)
                active = .cjk
            case .latin:
                if !latin.isEmpty, latin.last?.isWhitespace == false,
                   active != .latin, !character.isPunctuation {
                    latin.append(" ")
                }
                latin.append(character)
                active = .latin
            case .neutral:
                if character.isWhitespace {
                    if active == .latin, latin.last?.isWhitespace == false {
                        latin.append(" ")
                    }
                } else if active == .cjk {
                    cjk.append(character)
                } else if active == .latin {
                    latin.append(character)
                }
            }
        }
        return PosterBilingualSegments(
            cjk: cjk.trimmingCharacters(in: .whitespacesAndNewlines),
            latin: latin.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    public static func verticalTokens(in value: String) -> [PosterVerticalToken]? {
        var output: [PosterVerticalToken] = []
        var digits = ""
        func flushDigits() -> Bool {
            guard !digits.isEmpty else { return true }
            guard digits.count <= 2 else { return false }
            output.append(PosterVerticalToken(text: digits, isTateChuYoko: true))
            digits = ""
            return true
        }

        for character in value {
            if character.unicodeScalars.allSatisfy({ (0x30...0x39).contains($0.value) }) {
                digits.append(character)
                if digits.count > 2 { return nil }
                continue
            }
            guard flushDigits() else { return nil }
            if character.isWhitespace { continue }
            if isHan(character) || isKana(character) {
                output.append(PosterVerticalToken(text: String(character)))
            } else if let replacement = verticalPunctuation[character] {
                output.append(PosterVerticalToken(text: replacement))
            } else {
                return nil
            }
        }
        guard flushDigits(), !output.isEmpty else { return nil }
        return output
    }

    public static func isVerticalTitleSafe(_ value: String) -> Bool {
        verticalTokens(in: normalize(value)) != nil
    }

    static func deterministicHash(title: String, seed: Int) -> UInt64 {
        stableHash(normalize(title) + "|\(seed)")
    }

    static func deterministicHash(title: String, seed: Int, salt: String) -> UInt64 {
        stableHash(normalize(title) + "|\(seed)|\(salt)")
    }

    private static func scriptCounts(in value: String) -> ScriptCounts {
        var counts = ScriptCounts()
        value.unicodeScalars.forEach { scalar in
            switch scalar.value {
            case 0x0600...0x06FF, 0x0750...0x077F, 0x08A0...0x08FF:
                counts.arabic += 1
            case 0x0E00...0x0E7F:
                counts.thai += 1
            case 0xAC00...0xD7AF, 0x1100...0x11FF:
                counts.hangul += 1
            case 0x3040...0x30FF, 0x31F0...0x31FF:
                counts.kana += 1
            case 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF:
                counts.han += 1
            case 0x0041...0x005A, 0x0061...0x007A, 0x00C0...0x024F:
                counts.latin += 1
            default:
                break
            }
        }
        return counts
    }

    private static func scriptKind(for character: Character) -> ScriptKind {
        if isHan(character) || isKana(character) { return .cjk }
        if character.unicodeScalars.contains(where: {
            (0x0041...0x005A).contains($0.value)
                || (0x0061...0x007A).contains($0.value)
                || (0x00C0...0x024F).contains($0.value)
                || (0x0030...0x0039).contains($0.value)
        }) {
            return .latin
        }
        return .neutral
    }

    private static func isHan(_ character: Character) -> Bool {
        character.unicodeScalars.contains {
            (0x3400...0x4DBF).contains($0.value)
                || (0x4E00...0x9FFF).contains($0.value)
                || (0xF900...0xFAFF).contains($0.value)
        }
    }

    private static func isKana(_ character: Character) -> Bool {
        character.unicodeScalars.contains {
            (0x3040...0x30FF).contains($0.value) || (0x31F0...0x31FF).contains($0.value)
        }
    }

    private static let verticalPunctuation: [Character: String] = [
        "（": "︵", "）": "︶", "(": "︵", ")": "︶",
        "「": "﹁", "」": "﹂", "『": "﹃", "』": "﹄",
        "【": "︻", "】": "︼", "〈": "︿", "〉": "﹀",
        "《": "︽", "》": "︾", "，": "︐", "、": "︑",
        "。": "︒", "：": "︓", ":": "︓", "；": "︔", ";": "︔",
        "！": "︕", "!": "︕", "？": "︖", "?": "︖",
        "…": "︙", "—": "︱", "─": "︱", "ー": "｜", "・": "・",
    ]

    private static func normalize(_ title: String) -> String {
        title
            .precomposedStringWithCanonicalMapping
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    private static func stableHash(_ value: String) -> UInt64 {
        value.utf8.reduce(0xcbf29ce484222325) { partial, byte in
            (partial ^ UInt64(byte)) &* 0x100000001b3
        }
    }
}

private enum ScriptKind {
    case cjk
    case latin
    case neutral
}

private struct ScriptCounts {
    var arabic = 0
    var thai = 0
    var hangul = 0
    var kana = 0
    var han = 0
    var latin = 0
}
