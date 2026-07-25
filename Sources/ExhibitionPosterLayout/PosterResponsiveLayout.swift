import CoreText
import Foundation

public enum PosterContentTier: String, Codable, Sendable {
    case full
    case titleAndSecondary
    case titleOnly
}

public struct PosterContentVisibility: Equatable, Sendable {
    public let tier: PosterContentTier
    public let showsMetadata: Bool
    public let showsSecondaryTitle: Bool

    public init(tier: PosterContentTier) {
        self.tier = tier
        self.showsMetadata = tier == .full
        self.showsSecondaryTitle = tier != .titleOnly
    }
}

/// Width-driven unloading belongs to the cover engine, not the hanging geometry.
public enum PosterCoverResponsivePolicy {
    /// Existing metadata is 3.0–3.3% of width. At 168 pt it remains 5.0–5.5 pt;
    /// below this point the whole eyebrow/footer role is removed instead of compressed.
    public static let metadataRemovalWidth: CGFloat = 168

    /// Existing secondary copy is 5.0–6.5% of width. At 112 pt it remains 5.6–7.3 pt;
    /// below this point only the primary title remains.
    public static let secondaryRemovalWidth: CGFloat = 112

    public static func visibility(renderWidth: CGFloat) -> PosterContentVisibility {
        precondition(renderWidth.isFinite && renderWidth > 0)
        if renderWidth < secondaryRemovalWidth {
            return PosterContentVisibility(tier: .titleOnly)
        }
        if renderWidth < metadataRemovalWidth {
            return PosterContentVisibility(tier: .titleAndSecondary)
        }
        return PosterContentVisibility(tier: .full)
    }
}

public enum PosterTypographyRole: String, Codable, Sendable {
    case primary
    case secondary
}

public enum PosterFontWeightClass: Int, Codable, Comparable, Sendable {
    case regular = 0
    case medium = 1
    case semibold = 2
    case black = 3

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

public enum PosterSecondaryStyleRecipe: String, CaseIterable, Codable, Sendable {
    /// Recipe A: uppercase, semibold, and the widest tracking.
    case spacedSemibold
    /// Recipe B: one size step smaller, medium weight, restrained tracking.
    case compactMedium
    /// Recipe C: quiet regular copy with open tracking and the smallest scale.
    case quietRegular
}

/// Frozen translation-voice families from correction batch 10/11.
public enum PosterTranslationVoiceFamily: String, CaseIterable, Codable, Sendable {
    case f1QuietField = "F1"
    case f2AxialSignal = "F2"
    case f3BalancedGeometry = "F3"

    public var recipe: PosterSecondaryStyleRecipe {
        switch self {
        case .f1QuietField: .quietRegular
        case .f2AxialSignal: .spacedSemibold
        case .f3BalancedGeometry: .compactMedium
        }
    }
}

/// The approved family assignment lives in the production library. A cover always has a title
/// layout, motif and pattern, so the title-layout family is the production typography authority;
/// motif/pattern mappings remain queryable frozen metadata and never override the live title path.
public enum PosterTranslationVoiceAssignment {
    public static func family(for layout: PosterTitleLayout) -> PosterTranslationVoiceFamily {
        switch layout {
        case .monumental, .stacked, .splitGrid, .bilingualCross, .denseEditorial:
            .f1QuietField
        case .verticalColumns, .edgeBand, .rightToLeftBlock:
            .f2AxialSignal
        }
    }

    public static func family(for motif: PosterMotif) -> PosterTranslationVoiceFamily {
        switch motif {
        case .arc, .diagonalLine, .colorBand:
            .f2AxialSignal
        case .none, .circle, .quarterCircle, .offsetFrame, .concentricLines:
            .f3BalancedGeometry
        }
    }

    public static func family(for pattern: PosterPattern) -> PosterTranslationVoiceFamily {
        .f3BalancedGeometry
    }

    public static func recipe(for layout: PosterTitleLayout) -> PosterSecondaryStyleRecipe {
        family(for: layout).recipe
    }
}

public enum PosterSecondaryAnchor: String, CaseIterable, Codable, Hashable, Sendable {
    case topLeading
    case topTrailing
    case bottomLeading
    case bottomTrailing
    case leadingTop
    case leadingCenter
    case leadingBottom
    case trailingTop
    case trailingCenter
    case trailingBottom
}

/// Shared quantitative title envelopes. These are conservative layout geometry, not measured
/// ink coverage; decoration collision checks and secondary placement deliberately use one source.
public enum PosterTitleGeometry {
    public static func normalizedSafeRect(
        layout: PosterTitleLayout,
        variation: Int
    ) -> CGRect {
        switch layout {
        case .monumental:
            CGRect(x: 0.06, y: 0.16, width: 0.88, height: 0.68)
        case .stacked:
            CGRect(x: 0.08, y: 0.18, width: 0.84, height: 0.60)
        case .verticalColumns:
            CGRect(x: 0.40, y: 0.07, width: 0.53, height: 0.79)
        case .splitGrid:
            CGRect(x: 0.08, y: 0.17, width: 0.84, height: 0.64)
        case .edgeBand:
            variation.isMultiple(of: 2)
                ? CGRect(x: 0, y: 0.06, width: 0.24, height: 0.88)
                : CGRect(x: 0.76, y: 0.06, width: 0.24, height: 0.88)
        case .bilingualCross:
            CGRect(x: 0.07, y: 0.12, width: 0.88, height: 0.74)
        case .rightToLeftBlock:
            CGRect(x: 0.09, y: 0.20, width: 0.82, height: 0.50)
        case .denseEditorial:
            CGRect(x: 0.09, y: 0.16, width: 0.82, height: 0.68)
        }
    }

    public static func safeRect(
        layout: PosterTitleLayout,
        variation: Int,
        size: CGSize
    ) -> CGRect {
        let normalized = normalizedSafeRect(layout: layout, variation: variation)
        return CGRect(
            x: normalized.minX * size.width,
            y: normalized.minY * size.height,
            width: normalized.width * size.width,
            height: normalized.height * size.height
        )
    }
}

public struct PosterRoleTextStyle: Equatable, Sendable {
    public let role: PosterTypographyRole
    public let language: PosterLanguage
    public let fontSizeRatio: Double
    public let weight: PosterFontWeightClass
    public let trackingEm: Double
    public let uppercase: Bool

    public init(
        role: PosterTypographyRole,
        language: PosterLanguage,
        fontSizeRatio: Double,
        weight: PosterFontWeightClass,
        trackingEm: Double,
        uppercase: Bool
    ) {
        self.role = role
        self.language = language
        self.fontSizeRatio = fontSizeRatio
        self.weight = weight
        self.trackingEm = trackingEm
        self.uppercase = uppercase
    }

    /// Compatibility shorthand. Production composition uses the language-keyed style sheet below.
    public static let primary = PosterRoleStyleSheet.primary(language: .automatic)

    public static func secondary(_ recipe: PosterSecondaryStyleRecipe) -> Self {
        PosterRoleStyleSheet.secondary(language: .english, recipe: recipe)
    }

    public func differentiatedAxisCount(from primary: PosterRoleTextStyle) -> Int {
        var count = 0
        if abs(fontSizeRatio - primary.fontSizeRatio) > 0.001 { count += 1 }
        if weight != primary.weight { count += 1 }
        if abs(trackingEm - primary.trackingEm) > 0.001 { count += 1 }
        return count
    }
}

/// The typography contract is addressed by `(role, language)`. Ratios are shared where the
/// current proposal does not justify a script-specific size change, while casing and tracking
/// remain script-aware. This avoids treating an Arabic, Thai, or CJK secondary as Latin copy.
public enum PosterRoleStyleSheet {
    public static func primary(language: PosterLanguage) -> PosterRoleTextStyle {
        let tracking: Double
        switch language {
        case .arabic, .thai:
            tracking = 0
        case .chinese, .japanese, .korean, .chineseEnglish, .japaneseEnglish:
            tracking = -0.010
        default:
            tracking = -0.015
        }
        return PosterRoleTextStyle(
            role: .primary,
            language: language,
            fontSizeRatio: 0.180,
            weight: .black,
            trackingEm: tracking,
            uppercase: false
        )
    }

    public static func secondary(
        language: PosterLanguage,
        recipe: PosterSecondaryStyleRecipe
    ) -> PosterRoleTextStyle {
        let supportsCase: Bool
        switch language {
        case .english, .spanish, .swedish, .norwegian, .automatic:
            supportsCase = true
        default:
            supportsCase = false
        }
        let base: (Double, PosterFontWeightClass, Double, Bool)
        switch recipe {
        case .spacedSemibold:
            base = (0.060, .semibold, 0.080, true)
        case .compactMedium:
            base = (0.053, .medium, 0.025, true)
        case .quietRegular:
            base = (0.047, .regular, 0.060, false)
        }
        let scriptTracking: Double
        switch language {
        case .arabic, .thai:
            scriptTracking = min(base.2, 0.040)
        case .chinese, .japanese, .korean, .chineseEnglish, .japaneseEnglish:
            scriptTracking = min(base.2, 0.050)
        default:
            scriptTracking = base.2
        }
        return PosterRoleTextStyle(
            role: .secondary,
            language: language,
            fontSizeRatio: base.0,
            weight: base.1,
            trackingEm: scriptTracking,
            uppercase: supportsCase && base.3
        )
    }
}

public struct PosterBilingualCompositionPlan: Equatable, Sendable {
    public let primaryChunks: [String]
    public let secondaryChunks: [String]
    public let primaryFontSize: CGFloat
    public let secondaryFontSize: CGFloat
    public let primaryLineSpacing: CGFloat
    public let secondaryLineSpacing: CGFloat
    public let primaryGlyphBounds: CGRect
    public let secondaryGlyphBounds: CGRect?
    public let secondaryUnrotatedSize: CGSize
    public let requiredClearance: CGFloat
    public let actualClearance: CGFloat?
    public let secondaryAnchor: PosterSecondaryAnchor?
    public let secondaryAnchorAttempt: Int?
    public let secondaryScaleStep: Int?
    public let rotatesSecondary: Bool
    public let rendersSecondary: Bool
    public let primaryStyle: PosterRoleTextStyle
    public let secondaryStyle: PosterRoleTextStyle
    public let isInsideCanvas: Bool
    public let hasRequiredClearance: Bool
}

public enum PosterBilingualLayoutPlanner {
    /// Proposed hard minimum: three quarters of the secondary font's measured x-height.
    public static let clearanceXHeightMultiplier: CGFloat = 0.75
    public static let secondaryShrinkFactor: CGFloat = 0.82

    public static func plan(
        title: String,
        secondaryTitle: String?,
        language: PosterLanguage,
        lineCount: Int,
        variation: Int,
        size: CGSize,
        visibility: PosterContentVisibility,
        recipe: PosterSecondaryStyleRecipe,
        seed: Int = 0
    ) -> PosterBilingualCompositionPlan {
        precondition(size.width.isFinite && size.height.isFinite && size.width > 0 && size.height > 0)
        let unit = max(1, min(size.width, size.height))
        let segments = PosterLayoutEngine.bilingualSegments(in: title)
        let titleIsMixed = !segments.cjk.isEmpty && !segments.latin.isEmpty
        let primary = titleIsMixed ? segments.cjk : title
        let secondary = secondaryTitle
            ?? (segments.latin.isEmpty ? "EXHIBITION" : segments.latin)
        let rotatesSecondary = variation.isMultiple(of: 2)
        let primaryChunks = PosterLayoutEngine.balancedChunks(
            primary,
            count: min(4, max(1, lineCount)),
            language: language
        )
        let secondaryLineCount = min(
            4,
            max(
                rotatesSecondary ? 2 : 3,
                Int(ceil(Double(max(1, secondary.split(whereSeparator: { $0.isWhitespace }).count)) / 3.0))
            )
        )
        let primaryStyle = PosterRoleStyleSheet.primary(language: language)
        let secondaryLanguage = PosterLayoutEngine.detectLanguage(in: secondary)
        let secondaryStyle = PosterRoleStyleSheet.secondary(
            language: secondaryLanguage,
            recipe: recipe
        )
        let styledSecondary = secondaryStyle.uppercase ? secondary.uppercased() : secondary
        let secondaryChunks = PosterLayoutEngine.balancedChunks(
            styledSecondary,
            count: secondaryLineCount,
            language: .english
        )
        let edgeInset = max(2, unit * 0.045)
        let safeCanvas = CGRect(origin: .zero, size: size).insetBy(dx: edgeInset, dy: edgeInset)
        let primaryBaseRatio = min(
            0.22,
            max(0.135, 0.60 / Double(max(1, primaryChunks.count)))
        )
        let primaryLineSpacing = unit * -0.008
        var primaryFontSize = unit * primaryBaseRatio
        var primaryMetrics = measureBlock(
            chunks: primaryChunks,
            fontSize: primaryFontSize,
            language: language,
            weight: .black,
            trackingEm: primaryStyle.trackingEm,
            lineSpacing: primaryLineSpacing
        )
        let primaryMaximum = CGSize(
            width: min(safeCanvas.width, size.width * (rotatesSecondary ? 0.70 : 0.78)),
            height: min(safeCanvas.height, size.height * 0.68)
        )
        let primaryFit = min(
            1,
            primaryMaximum.width / max(1, primaryMetrics.size.width),
            primaryMaximum.height / max(1, primaryMetrics.size.height)
        )
        if primaryFit < 1 {
            primaryFontSize *= primaryFit
            primaryMetrics = measureBlock(
                chunks: primaryChunks,
                fontSize: primaryFontSize,
                language: language,
                weight: .black,
                trackingEm: primaryStyle.trackingEm,
                lineSpacing: primaryLineSpacing * primaryFit
            )
        }
        let primaryCenter = CGPoint(
            x: size.width * (rotatesSecondary ? 0.41 : 0.46),
            y: size.height * 0.47
        )
        let primaryBounds = centeredRect(
            size: primaryMetrics.size,
            preferredCenter: primaryCenter,
            inside: safeCanvas
        ) ?? safeCanvas

        guard visibility.showsSecondaryTitle, !secondary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return PosterBilingualCompositionPlan(
                primaryChunks: primaryChunks,
                secondaryChunks: secondaryChunks,
                primaryFontSize: primaryFontSize,
                secondaryFontSize: 0,
                primaryLineSpacing: primaryLineSpacing,
                secondaryLineSpacing: 0,
                primaryGlyphBounds: primaryBounds,
                secondaryGlyphBounds: nil,
                secondaryUnrotatedSize: .zero,
                requiredClearance: 0,
                actualClearance: nil,
                secondaryAnchor: nil,
                secondaryAnchorAttempt: nil,
                secondaryScaleStep: nil,
                rotatesSecondary: rotatesSecondary,
                rendersSecondary: false,
                primaryStyle: primaryStyle,
                secondaryStyle: secondaryStyle,
                isInsideCanvas: safeCanvas.contains(primaryBounds),
                hasRequiredClearance: true
            )
        }

        let baseSecondaryFontSize = unit * secondaryStyle.fontSizeRatio
        for (scaleStep, scale) in [CGFloat(1), secondaryShrinkFactor].enumerated() {
            let fontSize = baseSecondaryFontSize * scale
            let lineSpacing = unit * 0.004 * scale
            let metrics = measureBlock(
                chunks: secondaryChunks,
                fontSize: fontSize,
                language: secondaryLanguage,
                weight: secondaryStyle.weight,
                trackingEm: secondaryStyle.trackingEm,
                lineSpacing: lineSpacing
            )
            let renderedSize = rotatesSecondary
                ? CGSize(width: metrics.size.height, height: metrics.size.width)
                : metrics.size
            let requiredClearance = metrics.xHeight * clearanceXHeightMultiplier
            let candidates = candidateCenters(
                rotated: rotatesSecondary,
                renderedSize: renderedSize,
                canvas: safeCanvas,
                fullSize: size
            )
            let qualified = candidates.enumerated().compactMap { anchorIndex, candidate
                -> (Int, PosterSecondaryAnchor, CGRect, CGFloat)? in
                guard let secondaryBounds = centeredRect(
                    size: renderedSize,
                    preferredCenter: candidate.center,
                    inside: safeCanvas
                ) else { return nil }
                let actualClearance = rectangleClearance(primaryBounds, secondaryBounds)
                guard actualClearance + 0.000_1 >= requiredClearance else { return nil }
                return (anchorIndex, candidate.anchor, secondaryBounds, actualClearance)
            }
            if let selected = seededSelection(
                qualified,
                title: title + "\u{241F}" + secondary,
                seed: seed,
                salt: "secondary-anchor-bilingual-\(variation)-\(scaleStep)"
            ) {
                return PosterBilingualCompositionPlan(
                    primaryChunks: primaryChunks,
                    secondaryChunks: secondaryChunks,
                    primaryFontSize: primaryFontSize,
                    secondaryFontSize: fontSize,
                    primaryLineSpacing: primaryLineSpacing,
                    secondaryLineSpacing: lineSpacing,
                    primaryGlyphBounds: primaryBounds,
                    secondaryGlyphBounds: selected.2,
                    secondaryUnrotatedSize: metrics.size,
                    requiredClearance: requiredClearance,
                    actualClearance: selected.3,
                    secondaryAnchor: selected.1,
                    secondaryAnchorAttempt: selected.0,
                    secondaryScaleStep: scaleStep,
                    rotatesSecondary: rotatesSecondary,
                    rendersSecondary: true,
                    primaryStyle: primaryStyle,
                    secondaryStyle: secondaryStyle,
                    isInsideCanvas: safeCanvas.contains(primaryBounds) && safeCanvas.contains(selected.2),
                    hasRequiredClearance: true
                )
            }
        }

        return PosterBilingualCompositionPlan(
            primaryChunks: primaryChunks,
            secondaryChunks: secondaryChunks,
            primaryFontSize: primaryFontSize,
            secondaryFontSize: 0,
            primaryLineSpacing: primaryLineSpacing,
            secondaryLineSpacing: 0,
            primaryGlyphBounds: primaryBounds,
            secondaryGlyphBounds: nil,
            secondaryUnrotatedSize: .zero,
            requiredClearance: 0,
            actualClearance: nil,
            secondaryAnchor: nil,
            secondaryAnchorAttempt: nil,
            secondaryScaleStep: nil,
            rotatesSecondary: rotatesSecondary,
            rendersSecondary: false,
            primaryStyle: primaryStyle,
            secondaryStyle: secondaryStyle,
            isInsideCanvas: safeCanvas.contains(primaryBounds),
            hasRequiredClearance: true
        )
    }

    static func measureBlock(
        chunks: [String],
        fontSize: CGFloat,
        language: PosterLanguage,
        weight: PosterFontWeightClass,
        trackingEm: Double,
        lineSpacing: CGFloat
    ) -> (size: CGSize, xHeight: CGFloat) {
        let font = PosterTypography.measurementFont(
            size: fontSize,
            language: language,
            weight: weight
        )
        let padding = glyphPadding(language: language, fontSize: fontSize)
        var maximumWidth: CGFloat = 0
        var totalHeight: CGFloat = 0
        for chunk in chunks {
            let attributes: [NSAttributedString.Key: Any] = [
                NSAttributedString.Key(rawValue: kCTFontAttributeName as String): font,
                NSAttributedString.Key(rawValue: kCTKernAttributeName as String): fontSize * trackingEm,
            ]
            let line = CTLineCreateWithAttributedString(
                NSAttributedString(string: chunk, attributes: attributes)
            )
            var bounds = CTLineGetBoundsWithOptions(
                line,
                [.useGlyphPathBounds, .excludeTypographicLeading]
            )
            if bounds.isNull || bounds.isEmpty {
                var ascent: CGFloat = 0
                var descent: CGFloat = 0
                var leading: CGFloat = 0
                let width = CTLineGetTypographicBounds(line, &ascent, &descent, &leading)
                bounds = CGRect(x: 0, y: -descent, width: width, height: ascent + descent)
            }
            maximumWidth = max(maximumWidth, bounds.width + padding.leading + padding.trailing)
            totalHeight += bounds.height + padding.top + padding.bottom
        }
        totalHeight += CGFloat(max(0, chunks.count - 1)) * lineSpacing
        return (
            CGSize(width: max(1, maximumWidth), height: max(1, totalHeight)),
            max(1, CTFontGetXHeight(font))
        )
    }

    static func glyphPadding(
        language: PosterLanguage,
        fontSize: CGFloat
    ) -> (top: CGFloat, bottom: CGFloat, leading: CGFloat, trailing: CGFloat) {
        switch language {
        case .thai:
            // Thai combining marks extend above nominal ascenders.
            return (fontSize * 0.22, fontSize * 0.08, fontSize * 0.05, fontSize * 0.05)
        case .arabic:
            // Arabic contextual forms and descenders require asymmetric bottom clearance.
            return (fontSize * 0.08, fontSize * 0.20, fontSize * 0.06, fontSize * 0.06)
        case .chinese, .japanese, .chineseEnglish, .japaneseEnglish:
            // CJK punctuation may optically hang beyond the nominal em box.
            return (fontSize * 0.06, fontSize * 0.06, fontSize * 0.09, fontSize * 0.09)
        default:
            return (fontSize * 0.05, fontSize * 0.07, fontSize * 0.04, fontSize * 0.04)
        }
    }

    private static func candidateCenters(
        rotated: Bool,
        renderedSize: CGSize,
        canvas: CGRect,
        fullSize: CGSize
    ) -> [(anchor: PosterSecondaryAnchor, center: CGPoint)] {
        if rotated {
            let rightX = canvas.maxX - renderedSize.width / 2
            return [
                (.trailingCenter, CGPoint(x: rightX, y: fullSize.height * 0.56)),
                (.trailingTop, CGPoint(x: rightX, y: canvas.minY + renderedSize.height / 2)),
                (.trailingBottom, CGPoint(x: rightX, y: canvas.maxY - renderedSize.height / 2)),
            ]
        }
        return [
            (.bottomTrailing, CGPoint(
                x: canvas.maxX - renderedSize.width / 2,
                y: canvas.maxY - renderedSize.height / 2
            )),
            (.topTrailing, CGPoint(
                x: canvas.maxX - renderedSize.width / 2,
                y: canvas.minY + renderedSize.height / 2
            )),
            (.bottomLeading, CGPoint(
                x: canvas.minX + renderedSize.width / 2,
                y: canvas.maxY - renderedSize.height / 2
            )),
        ]
    }

    static func centeredRect(
        size: CGSize,
        preferredCenter: CGPoint,
        inside bounds: CGRect
    ) -> CGRect? {
        guard size.width <= bounds.width + 0.000_1,
              size.height <= bounds.height + 0.000_1 else { return nil }
        let x = min(
            max(preferredCenter.x - size.width / 2, bounds.minX),
            bounds.maxX - size.width
        )
        let y = min(
            max(preferredCenter.y - size.height / 2, bounds.minY),
            bounds.maxY - size.height
        )
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }

    static func rectangleClearance(_ first: CGRect, _ second: CGRect) -> CGFloat {
        if first.intersects(second) { return 0 }
        let dx = max(first.minX - second.maxX, second.minX - first.maxX, 0)
        let dy = max(first.minY - second.maxY, second.minY - first.maxY, 0)
        return hypot(dx, dy)
    }

    static func seededSelection<Element>(
        _ values: [Element],
        title: String,
        seed: Int,
        salt: String
    ) -> Element? {
        guard !values.isEmpty else { return nil }
        let hash = PosterLayoutEngine.deterministicHash(title: title, seed: seed, salt: salt)
        return values[Int(hash % UInt64(values.count))]
    }
}

public struct PosterSecondaryCompositionPlan: Equatable, Sendable {
    public let chunks: [String]
    public let fontSize: CGFloat
    public let lineSpacing: CGFloat
    public let unrotatedSize: CGSize
    public let glyphBounds: CGRect?
    public let requiredClearance: CGFloat
    public let actualClearance: CGFloat?
    public let anchor: PosterSecondaryAnchor?
    public let scaleStep: Int?
    public let rotatesSecondary: Bool
    public let rendersSecondary: Bool
    public let style: PosterRoleTextStyle
    public let isInsideCanvas: Bool
    public let hasRequiredClearance: Bool
}

/// Native secondary-title placement for the seven non-`bilingualCross` title layouts.
/// Every layout owns its anchor candidates; the planner only selects among candidates that
/// satisfy real glyph-path bounds, the frozen 0.75× x-height clearance and canvas containment.
public enum PosterSecondaryLayoutPlanner {
    public static func plan(
        secondaryTitle: String?,
        layout: PosterTitleLayout,
        variation: Int,
        size: CGSize,
        visibility: PosterContentVisibility,
        recipe: PosterSecondaryStyleRecipe,
        seed: Int = 0
    ) -> PosterSecondaryCompositionPlan {
        precondition(layout != .bilingualCross)
        precondition(size.width.isFinite && size.height.isFinite && size.width > 0 && size.height > 0)
        let secondary = secondaryTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let language = PosterLayoutEngine.detectLanguage(in: secondary)
        let style = PosterRoleStyleSheet.secondary(language: language, recipe: recipe)
        let styledSecondary = style.uppercase ? secondary.uppercased() : secondary
        let chunks = PosterLayoutEngine.balancedChunks(
            styledSecondary,
            count: secondaryLineCount(for: styledSecondary),
            language: language
        )
        guard visibility.showsSecondaryTitle, !secondary.isEmpty else {
            return unloaded(chunks: chunks, style: style, rotatesSecondary: rotates(layout: layout))
        }

        let unit = max(1, min(size.width, size.height))
        let edgeInset = max(2, unit * 0.045)
        let safeCanvas = CGRect(origin: .zero, size: size).insetBy(dx: edgeInset, dy: edgeInset)
        let titleBounds = PosterTitleGeometry.safeRect(
            layout: layout,
            variation: variation,
            size: size
        )
        let rotatesSecondary = rotates(layout: layout)
        let baseFontSize = unit * style.fontSizeRatio
        for (scaleStep, scale) in [CGFloat(1), PosterBilingualLayoutPlanner.secondaryShrinkFactor].enumerated() {
            let fontSize = baseFontSize * scale
            let lineSpacing = unit * 0.004 * scale
            let metrics = PosterBilingualLayoutPlanner.measureBlock(
                chunks: chunks,
                fontSize: fontSize,
                language: language,
                weight: style.weight,
                trackingEm: style.trackingEm,
                lineSpacing: lineSpacing
            )
            let renderedSize = rotatesSecondary
                ? CGSize(width: metrics.size.height, height: metrics.size.width)
                : metrics.size
            let requiredClearance = metrics.xHeight
                * PosterBilingualLayoutPlanner.clearanceXHeightMultiplier
            let qualified = candidateAnchors(
                layout: layout,
                variation: variation,
                renderedSize: renderedSize,
                canvas: safeCanvas
            ).compactMap { candidate -> (PosterSecondaryAnchor, CGRect, CGFloat)? in
                guard let bounds = PosterBilingualLayoutPlanner.centeredRect(
                    size: renderedSize,
                    preferredCenter: candidate.center,
                    inside: safeCanvas
                ) else { return nil }
                let clearance = PosterBilingualLayoutPlanner.rectangleClearance(titleBounds, bounds)
                guard clearance + 0.000_1 >= requiredClearance else { return nil }
                return (candidate.anchor, bounds, clearance)
            }
            if let selected = PosterBilingualLayoutPlanner.seededSelection(
                qualified,
                title: secondary,
                seed: seed,
                salt: "secondary-anchor-\(layout.rawValue)-\(variation)-\(scaleStep)"
            ) {
                return PosterSecondaryCompositionPlan(
                    chunks: chunks,
                    fontSize: fontSize,
                    lineSpacing: lineSpacing,
                    unrotatedSize: metrics.size,
                    glyphBounds: selected.1,
                    requiredClearance: requiredClearance,
                    actualClearance: selected.2,
                    anchor: selected.0,
                    scaleStep: scaleStep,
                    rotatesSecondary: rotatesSecondary,
                    rendersSecondary: true,
                    style: style,
                    isInsideCanvas: safeCanvas.contains(selected.1),
                    hasRequiredClearance: selected.2 + 0.000_1 >= requiredClearance
                )
            }
        }

        return unloaded(chunks: chunks, style: style, rotatesSecondary: rotatesSecondary)
    }

    private static func unloaded(
        chunks: [String],
        style: PosterRoleTextStyle,
        rotatesSecondary: Bool
    ) -> PosterSecondaryCompositionPlan {
        PosterSecondaryCompositionPlan(
            chunks: chunks,
            fontSize: 0,
            lineSpacing: 0,
            unrotatedSize: .zero,
            glyphBounds: nil,
            requiredClearance: 0,
            actualClearance: nil,
            anchor: nil,
            scaleStep: nil,
            rotatesSecondary: rotatesSecondary,
            rendersSecondary: false,
            style: style,
            isInsideCanvas: true,
            hasRequiredClearance: true
        )
    }

    private static func secondaryLineCount(for text: String) -> Int {
        let words = text.split(whereSeparator: \Character.isWhitespace).count
        guard words > 0 else { return 1 }
        return min(3, max(1, Int(ceil(Double(words) / 3.0))))
    }

    private static func rotates(layout: PosterTitleLayout) -> Bool {
        switch layout {
        case .verticalColumns, .edgeBand: true
        default: false
        }
    }

    private static func candidateAnchors(
        layout: PosterTitleLayout,
        variation: Int,
        renderedSize: CGSize,
        canvas: CGRect
    ) -> [(anchor: PosterSecondaryAnchor, center: CGPoint)] {
        let anchors: [PosterSecondaryAnchor]
        switch layout {
        case .monumental:
            anchors = [.topLeading, .topTrailing, .bottomLeading, .bottomTrailing]
        case .stacked:
            anchors = [.topTrailing, .bottomLeading, .topLeading, .bottomTrailing]
        case .verticalColumns:
            anchors = [.leadingTop, .leadingCenter, .leadingBottom]
        case .splitGrid:
            anchors = [.topLeading, .topTrailing, .bottomLeading, .bottomTrailing]
        case .edgeBand:
            anchors = variation.isMultiple(of: 2)
                ? [.trailingTop, .trailingCenter, .trailingBottom]
                : [.leadingTop, .leadingCenter, .leadingBottom]
        case .rightToLeftBlock:
            anchors = [.topLeading, .bottomLeading, .topTrailing, .bottomTrailing]
        case .denseEditorial:
            anchors = [.topTrailing, .bottomLeading, .topLeading, .bottomTrailing]
        case .bilingualCross:
            anchors = []
        }
        return anchors.map { anchor in
            (anchor, center(for: anchor, renderedSize: renderedSize, canvas: canvas))
        }
    }

    private static func center(
        for anchor: PosterSecondaryAnchor,
        renderedSize: CGSize,
        canvas: CGRect
    ) -> CGPoint {
        let leadingX = canvas.minX + renderedSize.width / 2
        let trailingX = canvas.maxX - renderedSize.width / 2
        let topY = canvas.minY + renderedSize.height / 2
        let bottomY = canvas.maxY - renderedSize.height / 2
        switch anchor {
        case .topLeading: return CGPoint(x: leadingX, y: topY)
        case .topTrailing: return CGPoint(x: trailingX, y: topY)
        case .bottomLeading: return CGPoint(x: leadingX, y: bottomY)
        case .bottomTrailing: return CGPoint(x: trailingX, y: bottomY)
        case .leadingTop: return CGPoint(x: leadingX, y: topY)
        case .leadingCenter: return CGPoint(x: leadingX, y: canvas.midY)
        case .leadingBottom: return CGPoint(x: leadingX, y: bottomY)
        case .trailingTop: return CGPoint(x: trailingX, y: topY)
        case .trailingCenter: return CGPoint(x: trailingX, y: canvas.midY)
        case .trailingBottom: return CGPoint(x: trailingX, y: bottomY)
        }
    }
}
