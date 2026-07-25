import SwiftUI

public struct PosterAspectRatio: Hashable, Sendable {
    public let width: CGFloat
    public let height: CGFloat

    public init(width: CGFloat, height: CGFloat) {
        precondition(width > 0 && height > 0, "Poster aspect-ratio dimensions must be positive")
        self.width = width
        self.height = height
    }

    public var value: CGFloat { width / height }

    public static let portraitTwoToThree = PosterAspectRatio(width: 2, height: 3)
    public static let landscapeFourToThree = PosterAspectRatio(width: 4, height: 3)
}

public struct ExhibitionPosterCover: View {
    public let title: String
    public let secondaryTitle: String?
    public let eyebrow: String?
    public let footer: String?
    public let language: PosterLanguage
    public let seed: Int
    public let paletteVersion: PosterPaletteVersion
    public let palette: PosterPalette?
    public let aspectRatio: PosterAspectRatio
    public let usesBackgroundGradient: Bool
    public let layoutOverride: PosterTitleLayout?
    public let alignmentOverride: PosterTitleAlignment?
    /// `nil` selects the frozen production recipe through `PosterTranslationVoiceAssignment`.
    /// A non-nil value is an explicit diagnostic/preview override.
    public let secondaryStyleRecipe: PosterSecondaryStyleRecipe?
    public let visibleViewportAspectRatio: CGFloat?

    private let engine = PosterLayoutEngine()

    public init(
        title: String,
        secondaryTitle: String? = nil,
        eyebrow: String? = nil,
        footer: String? = nil,
        language: PosterLanguage = .automatic,
        seed: Int = 0,
        paletteVersion: PosterPaletteVersion = .current,
        palette: PosterPalette? = nil,
        aspectRatio: PosterAspectRatio = .portraitTwoToThree,
        usesBackgroundGradient: Bool = false,
        layoutOverride: PosterTitleLayout? = nil,
        alignmentOverride: PosterTitleAlignment? = nil,
        secondaryStyleRecipe: PosterSecondaryStyleRecipe? = nil,
        visibleViewportAspectRatio: CGFloat? = nil
    ) {
        self.title = title
        self.secondaryTitle = secondaryTitle
        self.eyebrow = eyebrow
        self.footer = footer
        self.language = language
        self.seed = seed
        self.paletteVersion = paletteVersion
        self.palette = palette
        self.aspectRatio = aspectRatio
        self.usesBackgroundGradient = usesBackgroundGradient
        self.layoutOverride = layoutOverride
        self.alignmentOverride = alignmentOverride
        self.secondaryStyleRecipe = secondaryStyleRecipe
        self.visibleViewportAspectRatio = visibleViewportAspectRatio
    }

    public var body: some View {
        let plan = engine.plan(
            title: title,
            secondaryTitle: secondaryTitle,
            language: language,
            seed: seed,
            paletteVersion: paletteVersion,
            layoutOverride: layoutOverride,
            alignmentOverride: alignmentOverride
        )
        let appliedPalette = palette ?? .mutedPalette(
            title: title,
            seed: seed,
            paletteVersion: paletteVersion
        )
        GeometryReader { proxy in
            let size = proxy.size
            let visibleRect = visibleContentRect(in: size)
            let visibleSize = visibleRect.size
            let visibility = PosterCoverResponsivePolicy.visibility(renderWidth: visibleSize.width)
            let appliedSecondaryRecipe = secondaryStyleRecipe
                ?? PosterTranslationVoiceAssignment.recipe(for: plan.layout)
            let decoration = PosterDecorationPlan.generate(
                title: title,
                seed: seed,
                paletteVersion: paletteVersion
            )
            ZStack {
                backgroundLayer(palette: appliedPalette, variation: plan.variation)
                PosterField(palette: appliedPalette, plan: plan, decoration: decoration)
                ZStack {
                    titleLayer(
                        plan: plan,
                        size: visibleSize,
                        palette: appliedPalette,
                        visibility: visibility,
                        secondaryRecipe: appliedSecondaryRecipe
                    )
                    if plan.layout != .bilingualCross {
                        secondaryLayer(
                            plan: plan,
                            size: visibleSize,
                            palette: appliedPalette,
                            visibility: visibility,
                            recipe: appliedSecondaryRecipe
                        )
                    }
                    if visibility.showsMetadata {
                        metadataLayer(size: visibleSize, plan: plan, palette: appliedPalette)
                    }
                }
                .frame(width: visibleSize.width, height: visibleSize.height)
                .position(x: visibleRect.midX, y: visibleRect.midY)
            }
            .frame(width: size.width, height: size.height)
            .clipped()
            .environment(\.layoutDirection, plan.language.isRightToLeft ? .rightToLeft : .leftToRight)
        }
        .aspectRatio(aspectRatio.value, contentMode: .fit)
        .accessibilityElement(children: .combine)
        .accessibilityLabel([title, secondaryTitle, eyebrow, footer].compactMap { $0 }.joined(separator: ", "))
    }

    @ViewBuilder
    private func backgroundLayer(palette: PosterPalette, variation: Int) -> some View {
        if usesBackgroundGradient {
            LinearGradient(
                colors: [
                    palette.background,
                    palette.gradientEndColor(brightnessDelta: variation.isMultiple(of: 2) ? 0.04 : -0.04),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            palette.background
        }
    }

    @ViewBuilder
    private func titleLayer(
        plan: PosterLayoutPlan,
        size: CGSize,
        palette: PosterPalette,
        visibility: PosterContentVisibility,
        secondaryRecipe: PosterSecondaryStyleRecipe
    ) -> some View {
        switch plan.layout {
        case .monumental:
            monumental(plan: plan, size: size, palette: palette)
        case .stacked:
            stacked(plan: plan, size: size, palette: palette)
        case .verticalColumns:
            verticalColumns(plan: plan, size: size, palette: palette)
        case .splitGrid:
            splitGrid(plan: plan, size: size, palette: palette)
        case .edgeBand:
            edgeBand(plan: plan, size: size, palette: palette)
        case .bilingualCross:
            bilingualCross(
                plan: plan,
                size: size,
                palette: palette,
                visibility: visibility,
                secondaryRecipe: secondaryRecipe
            )
        case .rightToLeftBlock:
            rightToLeftBlock(plan: plan, size: size, palette: palette)
        case .denseEditorial:
            denseEditorial(plan: plan, size: size, palette: palette)
        }
    }

    private func monumental(
        plan: PosterLayoutPlan,
        size: CGSize,
        palette: PosterPalette
    ) -> some View {
        let metrics = PosterMetrics(size: size)
        let flowPolicy = PosterLayoutEngine.titleFlowPolicy(
            layout: plan.layout,
            language: plan.language,
            titleUnits: plan.titleUnits
        )
        return VStack(alignment: horizontalAlignment(plan.alignment), spacing: -metrics.unit * 0.01) {
            ForEach(Array(plan.chunks.enumerated()), id: \.offset) { _, chunk in
                Text(chunk)
                    .font(titleFont(size: metrics.unit * (plan.titleUnits <= 3 ? 0.31 : 0.24), language: plan.language))
                    .fontWeight(.black)
                    .tracking(-metrics.unit * 0.009)
                    .foregroundStyle(palette.titleColor)
                    .multilineTextAlignment(textAlignment(plan.alignment))
                    .posterTitleFlow(flowPolicy, containsWordBoundary: chunk.contains(where: \.isWhitespace))
            }
        }
            .frame(
                maxWidth: size.width * 0.88,
                maxHeight: size.height * 0.68,
                alignment: alignment(plan.alignment)
            )
            .offset(y: size.height * (plan.variation.isMultiple(of: 2) ? -0.04 : 0.07))
    }

    private func stacked(
        plan: PosterLayoutPlan,
        size: CGSize,
        palette: PosterPalette
    ) -> some View {
        let metrics = PosterMetrics(size: size)
        let flowPolicy = PosterLayoutEngine.titleFlowPolicy(
            layout: plan.layout,
            language: plan.language,
            titleUnits: plan.titleUnits
        )
        return VStack(alignment: horizontalAlignment(plan.alignment), spacing: -metrics.unit * 0.018) {
            ForEach(Array(plan.chunks.enumerated()), id: \.offset) { index, chunk in
                Text(chunk)
                    .font(titleFont(
                        size: metrics.unit * (index == 0 ? 0.22 : 0.185),
                        language: plan.language
                    ))
                    .fontWeight(index == 0 ? .black : .bold)
                    .foregroundStyle(
                        index == plan.chunks.count - 1 && plan.variation.isMultiple(of: 3)
                            ? palette.accent
                            : palette.titleColor
                    )
                    .posterTitleFlow(flowPolicy, containsWordBoundary: chunk.contains(where: \.isWhitespace))
            }
        }
        .frame(maxWidth: size.width * 0.84, alignment: alignment(plan.alignment))
        .position(x: size.width * xPosition(plan.alignment), y: size.height * 0.48)
    }

    private func verticalColumns(
        plan: PosterLayoutPlan,
        size: CGSize,
        palette: PosterPalette
    ) -> some View {
        let metrics = PosterMetrics(size: size)
        // HStack is laid out left-to-right. Reversing the enumerated chunks puts chunks[0]
        // at the visual right edge while retaining originalIndex == 0 for emphasis.
        let columns = Array(plan.chunks.enumerated().reversed())
        return HStack(alignment: .top, spacing: metrics.unit * 0.035) {
            ForEach(columns, id: \.offset) { originalIndex, chunk in
                let columnSize = metrics.unit * (originalIndex == 0 ? 0.17 : 0.145)
                let tokens = PosterLayoutEngine.verticalTokens(in: chunk) ?? []
                VStack(spacing: -metrics.unit * 0.006) {
                    ForEach(tokens.indices, id: \.self) { tokenIndex in
                        let token = tokens[tokenIndex]
                        Text(token.text)
                            .font(token.isTateChuYoko
                                ? .system(size: columnSize * 0.54, weight: .black, design: .default)
                                : titleFont(size: columnSize, language: plan.language))
                            .fontWeight(originalIndex == 0 ? .black : .bold)
                            .foregroundStyle(originalIndex == 0 ? palette.accent : palette.titleColor)
                            .frame(
                                width: columnSize,
                                height: token.isTateChuYoko ? columnSize * 0.82 : nil,
                                alignment: .center
                            )
                    }
                }
            }
        }
        .frame(
            maxWidth: size.width * 0.78,
            maxHeight: size.height * 0.76,
            alignment: .topTrailing
        )
        .position(x: size.width * 0.56, y: size.height * 0.47)
    }

    private func splitGrid(
        plan: PosterLayoutPlan,
        size: CGSize,
        palette: PosterPalette
    ) -> some View {
        let metrics = PosterMetrics(size: size)
        let flowPolicy = PosterLayoutEngine.titleFlowPolicy(
            layout: plan.layout,
            language: plan.language,
            titleUnits: plan.titleUnits
        )
        let columns = [
            GridItem(.flexible(), spacing: metrics.unit * 0.025),
            GridItem(.flexible()),
        ]
        return LazyVGrid(columns: columns, alignment: .leading, spacing: metrics.unit * 0.025) {
            ForEach(Array(plan.chunks.enumerated()), id: \.offset) { index, chunk in
                Text(chunk)
                    .font(titleFont(size: metrics.unit * 0.14, language: plan.language))
                    .fontWeight(.black)
                    .foregroundStyle(index.isMultiple(of: 3) ? palette.accent : palette.titleColor)
                    .posterTitleFlow(flowPolicy, containsWordBoundary: chunk.contains(where: \.isWhitespace))
                    .frame(maxWidth: .infinity, minHeight: metrics.unit * 0.22, alignment: .leading)
                    .overlay(alignment: .topLeading) {
                        Rectangle()
                            .fill(palette.titleColor.opacity(0.65))
                            .frame(height: max(1, metrics.unit * 0.006))
                    }
            }
        }
        .frame(width: size.width * 0.84)
        .position(x: size.width * 0.5, y: size.height * 0.49)
    }

    private func edgeBand(
        plan: PosterLayoutPlan,
        size: CGSize,
        palette: PosterPalette
    ) -> some View {
        let metrics = PosterMetrics(size: size)
        let bandWidth = max(metrics.unit * 0.22, 28)
        let bandAlignment: Alignment = plan.variation.isMultiple(of: 2) ? .leading : .trailing
        let flowPolicy = PosterLayoutEngine.titleFlowPolicy(
            layout: plan.layout,
            language: plan.language,
            titleUnits: plan.titleUnits
        )
        return ZStack {
            Rectangle().fill(palette.bandColor)
            if plan.language.supportsVerticalTitle,
               let tokens = PosterLayoutEngine.verticalTokens(in: plan.chunks.joined()) {
                let tokenExtent = min(
                    metrics.unit * 0.16,
                    size.height * 0.76 / CGFloat(max(1, tokens.count))
                )
                VStack(spacing: -metrics.unit * 0.006) {
                    ForEach(tokens.indices, id: \.self) { index in
                        let token = tokens[index]
                        Text(token.text)
                            .font(token.isTateChuYoko
                                ? .system(size: tokenExtent * 0.54, weight: .black, design: .default)
                                : titleFont(size: tokenExtent, language: plan.language))
                            .fontWeight(.black)
                            .foregroundStyle(palette.bandTextColor)
                            .frame(
                                width: bandWidth,
                                height: token.isTateChuYoko ? tokenExtent * 0.82 : tokenExtent,
                                alignment: .center
                            )
                    }
                }
                .frame(width: bandWidth, height: size.height * 0.84)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(plan.chunks.enumerated()), id: \.offset) { _, chunk in
                        Text(chunk)
                            .font(titleFont(size: metrics.unit * 0.18, language: plan.language))
                            .fontWeight(.black)
                            .foregroundStyle(palette.bandTextColor)
                            .posterTitleFlow(
                                flowPolicy,
                                containsWordBoundary: chunk.contains(where: \.isWhitespace)
                            )
                    }
                }
                // This becomes the vertical text span after the quarter-turn.
                .frame(width: max(size.height * 0.72, metrics.unit * 0.7))
                .rotationEffect(.degrees(-90))
                .frame(width: bandWidth, height: size.height * 0.84)
            }
        }
        .frame(width: bandWidth, height: size.height)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: bandAlignment)
    }

    private func bilingualCross(
        plan: PosterLayoutPlan,
        size: CGSize,
        palette: PosterPalette,
        visibility: PosterContentVisibility,
        secondaryRecipe: PosterSecondaryStyleRecipe
    ) -> some View {
        let composition = PosterBilingualLayoutPlanner.plan(
            title: title,
            secondaryTitle: secondaryTitle,
            language: plan.language,
            lineCount: plan.lineCount,
            variation: plan.variation,
            size: size,
            visibility: visibility,
            recipe: secondaryRecipe,
            seed: seed
        )
        return ZStack {
            VStack(alignment: .leading, spacing: composition.primaryLineSpacing) {
                ForEach(Array(composition.primaryChunks.enumerated()), id: \.offset) { _, chunk in
                    Text(chunk)
                        .font(titleFont(size: composition.primaryFontSize, language: plan.language))
                        .fontWeight(.black)
                        .tracking(composition.primaryFontSize * composition.primaryStyle.trackingEm)
                        .foregroundStyle(palette.titleColor)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .position(
                x: composition.primaryGlyphBounds.midX,
                y: composition.primaryGlyphBounds.midY
            )
            if composition.rendersSecondary, let secondaryBounds = composition.secondaryGlyphBounds {
                VStack(alignment: .trailing, spacing: composition.secondaryLineSpacing) {
                    ForEach(Array(composition.secondaryChunks.enumerated()), id: \.offset) { _, chunk in
                        Text(chunk)
                            .font(.system(
                                size: composition.secondaryFontSize,
                                weight: fontWeight(composition.secondaryStyle.weight),
                                design: .default
                            ))
                            .tracking(
                                composition.secondaryFontSize * composition.secondaryStyle.trackingEm
                            )
                            .foregroundStyle(palette.accent)
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
                .frame(
                    width: composition.secondaryUnrotatedSize.width,
                    height: composition.secondaryUnrotatedSize.height
                )
                .rotationEffect(composition.rotatesSecondary ? .degrees(-90) : .zero)
                .position(x: secondaryBounds.midX, y: secondaryBounds.midY)
            }
        }
    }

    @ViewBuilder
    private func secondaryLayer(
        plan: PosterLayoutPlan,
        size: CGSize,
        palette: PosterPalette,
        visibility: PosterContentVisibility,
        recipe: PosterSecondaryStyleRecipe
    ) -> some View {
        let composition = PosterSecondaryLayoutPlanner.plan(
            secondaryTitle: secondaryTitle,
            layout: plan.layout,
            variation: plan.variation,
            size: size,
            visibility: visibility,
            recipe: recipe,
            seed: seed
        )
        if composition.rendersSecondary, let bounds = composition.glyphBounds {
            VStack(alignment: .trailing, spacing: composition.lineSpacing) {
                ForEach(Array(composition.chunks.enumerated()), id: \.offset) { _, chunk in
                    Text(chunk)
                        .font(.system(
                            size: composition.fontSize,
                            weight: fontWeight(composition.style.weight),
                            design: .default
                        ))
                        .tracking(composition.fontSize * composition.style.trackingEm)
                        .foregroundStyle(palette.accent)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .frame(
                width: composition.unrotatedSize.width,
                height: composition.unrotatedSize.height
            )
            .rotationEffect(composition.rotatesSecondary ? .degrees(-90) : .zero)
            .position(x: bounds.midX, y: bounds.midY)
        }
    }

    private func rightToLeftBlock(
        plan: PosterLayoutPlan,
        size: CGSize,
        palette: PosterPalette
    ) -> some View {
        let metrics = PosterMetrics(size: size)
        // In an RTL environment SwiftUI's visual right edge is `.leading`.
        let directionAwareAlignment: PosterTitleAlignment = plan.alignment == .trailing
            ? .leading
            : plan.alignment
        let overlayAlignment: Alignment = directionAwareAlignment == .center
            ? .bottom
            : .bottomLeading
        let flowPolicy = PosterLayoutEngine.titleFlowPolicy(
            layout: plan.layout,
            language: plan.language,
            titleUnits: plan.titleUnits
        )
        return VStack(alignment: horizontalAlignment(directionAwareAlignment), spacing: -metrics.unit * 0.018) {
            ForEach(Array(plan.chunks.enumerated()), id: \.offset) { _, chunk in
                Text(chunk)
                    .font(titleFont(size: metrics.unit * 0.21, language: .arabic))
                    .fontWeight(.black)
                    .foregroundStyle(palette.titleColor)
                    .multilineTextAlignment(textAlignment(directionAwareAlignment))
                    .posterTitleFlow(flowPolicy, containsWordBoundary: chunk.contains(where: \.isWhitespace))
            }
        }
            .frame(
                width: size.width * 0.82,
                alignment: alignment(directionAwareAlignment)
            )
            .position(x: size.width * 0.5, y: size.height * 0.45)
            .overlay(alignment: overlayAlignment) {
                Rectangle()
                    .fill(palette.accent)
                    .frame(width: size.width * 0.4, height: max(2, metrics.unit * 0.025))
                    .offset(y: size.height * 0.11)
            }
    }

    private func denseEditorial(
        plan: PosterLayoutPlan,
        size: CGSize,
        palette: PosterPalette
    ) -> some View {
        let metrics = PosterMetrics(size: size)
        let flowPolicy = PosterLayoutEngine.titleFlowPolicy(
            layout: plan.layout,
            language: plan.language,
            titleUnits: plan.titleUnits
        )
        return VStack(alignment: horizontalAlignment(plan.alignment), spacing: metrics.unit * 0.006) {
            ForEach(Array(plan.chunks.enumerated()), id: \.offset) { index, chunk in
                Text(chunk)
                    .font(titleFont(
                        size: metrics.unit * PosterLayoutEngine.baseFontUnitRatio(
                            layout: plan.layout,
                            index: index,
                            titleUnits: plan.titleUnits,
                            lineCount: plan.lineCount
                        ),
                        language: plan.language
                    ))
                    .fontWeight(index == 0 ? .black : .semibold)
                    .foregroundStyle(index == 1 ? palette.accent : palette.titleColor)
                    .posterTitleFlow(flowPolicy, containsWordBoundary: chunk.contains(where: \.isWhitespace))
                    .frame(maxWidth: .infinity, alignment: alignment(plan.alignment))
            }
        }
        .frame(width: size.width * 0.82, height: size.height * 0.68)
        .position(x: size.width * 0.5, y: size.height * 0.5)
    }

    private func metadataLayer(
        size: CGSize,
        plan: PosterLayoutPlan,
        palette: PosterPalette
    ) -> some View {
        let metrics = PosterMetrics(size: size)
        return VStack(
            alignment: plan.language.isRightToLeft ? .trailing : .leading,
            spacing: metrics.unit * 0.01
        ) {
            if let eyebrow, !eyebrow.isEmpty {
                Text(eyebrow.uppercased())
                    .font(.system(size: metrics.unit * 0.033, weight: .bold, design: .monospaced))
                    .tracking(metrics.unit * 0.004)
            }
            Spacer()
            if let footer, !footer.isEmpty {
                Text(footer)
                    .font(.system(size: metrics.unit * 0.03, weight: .medium, design: .monospaced))
                    .lineLimit(2)
            }
        }
        .foregroundStyle(palette.metadataColor)
        .frame(
            width: size.width * 0.86,
            height: size.height * 0.9,
            alignment: plan.language.isRightToLeft ? .trailing : .leading
        )
    }

    private func titleFont(size: CGFloat, language: PosterLanguage) -> Font {
        PosterTypography.titleFont(size: size, language: language)
    }

    private func visibleContentRect(in size: CGSize) -> CGRect {
        guard let visibleViewportAspectRatio,
              visibleViewportAspectRatio.isFinite,
              visibleViewportAspectRatio > 0 else {
            return CGRect(origin: .zero, size: size)
        }
        let sourceAspectRatio = size.width / size.height
        if visibleViewportAspectRatio > sourceAspectRatio {
            let height = size.width / visibleViewportAspectRatio
            return CGRect(
                x: 0,
                y: (size.height - height) / 2,
                width: size.width,
                height: height
            )
        }
        if visibleViewportAspectRatio < sourceAspectRatio {
            let width = size.height * visibleViewportAspectRatio
            return CGRect(
                x: (size.width - width) / 2,
                y: 0,
                width: width,
                height: size.height
            )
        }
        return CGRect(origin: .zero, size: size)
    }

    private func fontWeight(_ value: PosterFontWeightClass) -> Font.Weight {
        switch value {
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .black: .black
        }
    }

    private func xPosition(_ alignment: PosterTitleAlignment) -> CGFloat {
        switch alignment {
        case .leading: 0.44
        case .center: 0.5
        case .trailing: 0.56
        }
    }

    private func alignment(_ value: PosterTitleAlignment) -> Alignment {
        switch value {
        case .leading: .leading
        case .center: .center
        case .trailing: .trailing
        }
    }

    private func horizontalAlignment(_ value: PosterTitleAlignment) -> HorizontalAlignment {
        switch value {
        case .leading: .leading
        case .center: .center
        case .trailing: .trailing
        }
    }

    private func textAlignment(_ value: PosterTitleAlignment) -> TextAlignment {
        switch value {
        case .leading: .leading
        case .center: .center
        case .trailing: .trailing
        }
    }
}

private struct PosterMetrics {
    let unit: CGFloat

    init(size: CGSize) {
        unit = max(1, min(size.width, size.height))
    }
}

private struct PosterTitleFlowModifier: ViewModifier {
    let policy: PosterTitleFlowPolicy
    let containsWordBoundary: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if policy.wrapping == .wordBoundaryWithinChunk, containsWordBoundary {
            // Unlimited line count is deliberate: this branch can only be selected by the
            // space-delimited layout whitelist and therefore cannot synthesize an ellipsis.
            content
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            // Tokenizer-sensitive scripts never wrap in the View. The very low scale floor
            // keeps the complete chunk visible instead of falling through to an ellipsis.
            content
                .lineLimit(1)
                .minimumScaleFactor(policy.singleLineMinimumScaleFactor)
                .allowsTightening(true)
        }
    }
}

private extension View {
    func posterTitleFlow(
        _ policy: PosterTitleFlowPolicy,
        containsWordBoundary: Bool
    ) -> some View {
        modifier(PosterTitleFlowModifier(
            policy: policy,
            containsWordBoundary: containsWordBoundary
        ))
    }
}

private struct PosterField: View {
    let palette: PosterPalette
    let plan: PosterLayoutPlan
    let decoration: PosterDecorationPlan

    var body: some View {
        Canvas { context, size in
            guard decoration.motif != .none else { return }
            let geometry = motifGeometry(in: size)
            let overlapsTitle = decoration.overlapsTitle(
                layout: plan.layout,
                variation: plan.variation,
                aspectRatio: PosterAspectRatio(width: size.width, height: size.height)
            )
            let adjusted = decoration.overlapAdjustedOpacities(overlapsTitle: overlapsTitle)
            let opacities = palette.resolvedDecorationOpacities(
                motif: adjusted.motif,
                pattern: adjusted.pattern
            )
            context.fill(
                geometry.path,
                with: .color(palette.decorationColor.opacity(opacities.motif))
            )
            guard decoration.pattern != .none, opacities.pattern > 0 else { return }
            var patternContext = context
            patternContext.clip(to: geometry.path)
            drawPattern(
                in: &patternContext,
                bounds: geometry.path.boundingRect,
                opacity: opacities.pattern,
                unit: min(size.width, size.height)
            )
        }
        .allowsHitTesting(false)
    }

    private func motifGeometry(in size: CGSize) -> PosterMotifGeometry {
        let extent = size.width * decoration.sizeScale
        let center = CGPoint(
            x: size.width * decoration.positionX,
            y: size.height * decoration.positionY
        )
        let angle = Angle.degrees(decoration.rotationDegrees)
        let transform = CGAffineTransform(translationX: center.x, y: center.y)
            .rotated(by: angle.radians)
        let lineWidth = max(1, extent * 0.055)
        var local = Path()

        switch decoration.motif {
        case .none:
            break
        case .circle:
            local.addEllipse(in: CGRect(
                x: -extent / 2,
                y: -extent / 2,
                width: extent,
                height: extent
            ))
        case .arc:
            local.addArc(
                center: .zero,
                radius: extent * 0.43,
                startAngle: .degrees(205),
                endAngle: .degrees(515),
                clockwise: false
            )
            local = local.strokedPath(StrokeStyle(lineWidth: extent * 0.12, lineCap: .round))
        case .quarterCircle:
            local.move(to: .zero)
            local.addArc(
                center: .zero,
                radius: extent * 0.5,
                startAngle: .degrees(0),
                endAngle: .degrees(90),
                clockwise: false
            )
            local.closeSubpath()
        case .diagonalLine:
            local.move(to: CGPoint(x: -extent / 2, y: -extent / 2))
            local.addLine(to: CGPoint(x: extent / 2, y: extent / 2))
            local = local.strokedPath(StrokeStyle(lineWidth: extent * 0.085, lineCap: .square))
        case .colorBand:
            local.addRect(CGRect(
                x: -extent / 2,
                y: -extent * 0.105,
                width: extent,
                height: extent * 0.21
            ))
        case .offsetFrame:
            let first = Path(roundedRect: CGRect(
                x: -extent * 0.43,
                y: -extent * 0.34,
                width: extent * 0.72,
                height: extent * 0.72
            ), cornerRadius: extent * 0.015)
                .strokedPath(StrokeStyle(lineWidth: lineWidth))
            let second = Path(roundedRect: CGRect(
                x: -extent * 0.29,
                y: -extent * 0.43,
                width: extent * 0.72,
                height: extent * 0.72
            ), cornerRadius: extent * 0.015)
                .strokedPath(StrokeStyle(lineWidth: lineWidth))
            local.addPath(first)
            local.addPath(second)
        case .concentricLines:
            for scale in [0.36, 0.58, 0.82, 1.0] {
                let diameter = extent * scale
                let ring = Path(ellipseIn: CGRect(
                    x: -diameter / 2,
                    y: -diameter / 2,
                    width: diameter,
                    height: diameter
                )).strokedPath(StrokeStyle(lineWidth: lineWidth * 0.72))
                local.addPath(ring)
            }
        }
        return PosterMotifGeometry(path: local.applying(transform))
    }

    private func drawPattern(
        in context: inout GraphicsContext,
        bounds: CGRect,
        opacity: Double,
        unit: CGFloat
    ) {
        let color = palette.decorationColor.opacity(opacity)
        let spacing = max(5, unit * 0.052)
        switch decoration.pattern {
        case .none:
            break
        case .dotGrid:
            let radius = max(0.8, unit * 0.005)
            for x in stride(from: bounds.minX - spacing, through: bounds.maxX + spacing, by: spacing) {
                for y in stride(from: bounds.minY - spacing, through: bounds.maxY + spacing, by: spacing) {
                    context.fill(
                        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                        with: .color(color)
                    )
                }
            }
        case .parallelLines:
            var lines = Path()
            for y in stride(from: bounds.minY - bounds.width, through: bounds.maxY + bounds.width, by: spacing) {
                lines.move(to: CGPoint(x: bounds.minX - spacing, y: y))
                lines.addLine(to: CGPoint(x: bounds.maxX + spacing, y: y - bounds.width * 0.32))
            }
            context.stroke(lines, with: .color(color), lineWidth: max(0.7, unit * 0.004))
        case .concentricRings:
            var rings = Path()
            let center = CGPoint(x: bounds.midX, y: bounds.midY)
            let maximumRadius = hypot(bounds.width, bounds.height) * 0.6
            for radius in stride(from: spacing, through: maximumRadius, by: spacing) {
                rings.addEllipse(in: CGRect(
                    x: center.x - radius,
                    y: center.y - radius,
                    width: radius * 2,
                    height: radius * 2
                ))
            }
            context.stroke(rings, with: .color(color), lineWidth: max(0.7, unit * 0.004))
        }
    }

}

private struct PosterMotifGeometry {
    let path: Path
}

@ViewBuilder
@MainActor
public func exhibitionPosterCover(
    title: String,
    secondaryTitle: String? = nil,
    eyebrow: String? = nil,
    footer: String? = nil,
    language: PosterLanguage = .automatic,
    seed: Int = 0,
    paletteVersion: PosterPaletteVersion = .current,
    palette: PosterPalette? = nil,
    aspectRatio: PosterAspectRatio = .portraitTwoToThree,
    usesBackgroundGradient: Bool = false,
    layoutOverride: PosterTitleLayout? = nil,
    alignmentOverride: PosterTitleAlignment? = nil,
    secondaryStyleRecipe: PosterSecondaryStyleRecipe? = nil
) -> some View {
    ExhibitionPosterCover(
        title: title,
        secondaryTitle: secondaryTitle,
        eyebrow: eyebrow,
        footer: footer,
        language: language,
        seed: seed,
        paletteVersion: paletteVersion,
        palette: palette,
        aspectRatio: aspectRatio,
        usesBackgroundGradient: usesBackgroundGradient,
        layoutOverride: layoutOverride,
        alignmentOverride: alignmentOverride,
        secondaryStyleRecipe: secondaryStyleRecipe
    )
}

#Preview("Injected palette · 4:3") {
    ExhibitionPosterCover(
        title: "未來 Future 記憶 Memory",
        eyebrow: "CONTEMPORARY ART",
        footer: "2026",
        language: .automatic,
        seed: 4,
        palette: PosterPalette(
            background: Color(hue: 215 / 360, saturation: 0.18, brightness: 0.9),
            titleColor: Color(hue: 215 / 360, saturation: 0.36, brightness: 0.2),
            accent: Color(red: 0.64, green: 0.48, blue: 0.2)
        ),
        aspectRatio: .landscapeFourToThree,
        usesBackgroundGradient: true
    )
    .frame(width: 640, height: 480)
    .padding()
}
