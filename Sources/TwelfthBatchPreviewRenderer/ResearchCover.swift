import ExhibitionPosterLayout
import SwiftUI

struct ResearchCoverFixture: Identifiable, Sendable {
    let id: String
    let title: String
    let secondary: String
    let language: PosterLanguage
}

let researchFixtures: [ResearchCoverFixture] = [
    .init(id: "ar", title: "ذاكرة المكان", secondary: "MEMORY OF PLACE", language: .arabic),
    .init(id: "th", title: "เวลาและร่องรอย", secondary: "TIME AND TRACE", language: .thai),
    .init(id: "zh", title: "明日檔案", secondary: "ARCHIVE OF TOMORROW", language: .chineseEnglish),
    .init(id: "ja", title: "光の余白", secondary: "THE SPACE OF LIGHT", language: .japaneseEnglish),
    .init(id: "ko", title: "경계의 리듬", secondary: "RHYTHM OF BORDERS", language: .korean),
]

struct ResearchPosterCover: View {
    let fixture: ResearchCoverFixture
    let seed: Int
    let layout: PosterTitleLayout
    let axis: ResearchVoiceAxis
    let serifCandidate: ResearchSerifCandidate
    let visibleViewportAspectRatio: CGFloat?
    let paletteVersion: PosterPaletteVersion

    private let plan: PosterLayoutPlan
    private let palette: PosterPalette
    private let decoration: PosterDecorationPlan

    init(
        fixture: ResearchCoverFixture,
        seed: Int,
        layout: PosterTitleLayout,
        axis: ResearchVoiceAxis,
        serifCandidate: ResearchSerifCandidate,
        visibleViewportAspectRatio: CGFloat? = nil,
        paletteVersion: PosterPaletteVersion = .v2
    ) {
        self.fixture = fixture
        self.seed = seed
        self.layout = layout
        self.axis = axis
        self.serifCandidate = serifCandidate
        self.visibleViewportAspectRatio = visibleViewportAspectRatio
        self.paletteVersion = paletteVersion
        self.plan = PosterLayoutEngine().plan(
            title: fixture.title,
            secondaryTitle: fixture.secondary,
            language: fixture.language,
            seed: seed,
            paletteVersion: paletteVersion,
            layoutOverride: layout
        )
        self.palette = PosterPalette.mutedPalette(
            title: fixture.title,
            seed: seed,
            paletteVersion: paletteVersion
        )
        self.decoration = PosterDecorationPlan.generate(
            title: fixture.title,
            seed: seed,
            paletteVersion: paletteVersion
        )
    }

    var body: some View {
        GeometryReader { proxy in
            let visibleRect = visibleContentRect(in: proxy.size)
            let visibleSize = visibleRect.size
            ZStack {
                palette.background
                ResearchDecorationField(palette: palette, plan: plan, decoration: decoration)
                titleLayer(size: visibleSize)
                    .frame(width: visibleSize.width, height: visibleSize.height)
                    .position(x: visibleRect.midX, y: visibleRect.midY)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
            .environment(\.layoutDirection, plan.language.isRightToLeft ? .rightToLeft : .leftToRight)
        }
        .aspectRatio(0.75, contentMode: .fit)
        .accessibilityLabel("\(fixture.title), \(fixture.secondary), \(axis.rawValue)")
    }

    @ViewBuilder
    private func titleLayer(size: CGSize) -> some View {
        ZStack {
            switch plan.layout {
            case .monumental:
                monumental(size: size)
            case .stacked:
                stacked(size: size)
            case .verticalColumns:
                verticalColumns(size: size)
            case .splitGrid:
                splitGrid(size: size)
            case .edgeBand:
                edgeBand(size: size)
            case .bilingualCross:
                bilingualCross(size: size)
            case .rightToLeftBlock:
                rightToLeftBlock(size: size)
            case .denseEditorial:
                denseEditorial(size: size)
            }
            if plan.layout != .bilingualCross, size.width >= 112 {
                secondaryLabel(size: size)
            }
        }
    }

    private func monumental(size: CGSize) -> some View {
        let unit = min(size.width, size.height)
        return VStack(alignment: stackAlignment, spacing: -unit * 0.01) {
            ForEach(Array(plan.chunks.enumerated()), id: \.offset) { _, chunk in
                titleText(chunk, size: unit * (plan.titleUnits <= 3 ? 0.31 : 0.24))
                    .tracking(-unit * 0.009)
                    .minimumScaleFactor(0.30)
            }
        }
        .frame(maxWidth: size.width * 0.88, maxHeight: size.height * 0.68, alignment: viewAlignment)
        .offset(y: size.height * (plan.variation.isMultiple(of: 2) ? -0.04 : 0.07))
    }

    private func stacked(size: CGSize) -> some View {
        let unit = min(size.width, size.height)
        return VStack(alignment: stackAlignment, spacing: -unit * 0.018) {
            ForEach(Array(plan.chunks.enumerated()), id: \.offset) { index, chunk in
                titleText(chunk, size: unit * (index == 0 ? 0.22 : 0.185))
                    .foregroundStyle(index == plan.chunks.count - 1 && plan.variation.isMultiple(of: 3)
                        ? palette.accent : palette.titleColor)
                    .minimumScaleFactor(0.30)
            }
        }
        .frame(maxWidth: size.width * 0.84, alignment: viewAlignment)
        .position(x: size.width * xPosition, y: size.height * 0.48)
    }

    private func verticalColumns(size: CGSize) -> some View {
        let unit = min(size.width, size.height)
        let columns = Array(plan.chunks.enumerated().reversed())
        return HStack(alignment: .top, spacing: unit * 0.035) {
            ForEach(columns, id: \.offset) { originalIndex, chunk in
                let extent = unit * (originalIndex == 0 ? 0.17 : 0.145)
                VStack(spacing: -unit * 0.006) {
                    ForEach(Array(chunk.enumerated()), id: \.offset) { _, character in
                        titleText(String(character), size: extent)
                            .foregroundStyle(originalIndex == 0 ? palette.accent : palette.titleColor)
                            .frame(width: extent, height: extent)
                    }
                }
            }
        }
        .frame(maxWidth: size.width * 0.78, maxHeight: size.height * 0.76, alignment: .topTrailing)
        .position(x: size.width * 0.56, y: size.height * 0.47)
    }

    private func splitGrid(size: CGSize) -> some View {
        let unit = min(size.width, size.height)
        let columns = [GridItem(.flexible(), spacing: unit * 0.025), GridItem(.flexible())]
        return LazyVGrid(columns: columns, alignment: .leading, spacing: unit * 0.025) {
            ForEach(Array(plan.chunks.enumerated()), id: \.offset) { index, chunk in
                titleText(chunk, size: unit * 0.14)
                    .foregroundStyle(index.isMultiple(of: 3) ? palette.accent : palette.titleColor)
                    .minimumScaleFactor(0.30)
                    .frame(maxWidth: .infinity, minHeight: unit * 0.22, alignment: .leading)
                    .overlay(alignment: .topLeading) {
                        Rectangle().fill(palette.titleColor.opacity(0.65)).frame(height: max(1, unit * 0.006))
                    }
            }
        }
        .frame(width: size.width * 0.84)
        .position(x: size.width * 0.5, y: size.height * 0.49)
    }

    private func edgeBand(size: CGSize) -> some View {
        let unit = min(size.width, size.height)
        let bandWidth = max(unit * 0.22, 28)
        let bandAlignment: Alignment = plan.variation.isMultiple(of: 2) ? .leading : .trailing
        return ZStack {
            Rectangle().fill(palette.bandColor)
            if plan.language.supportsVerticalTitle {
                let characters = Array(plan.chunks.joined())
                let extent = min(unit * 0.16, size.height * 0.76 / CGFloat(max(1, characters.count)))
                VStack(spacing: -unit * 0.006) {
                    ForEach(Array(characters.enumerated()), id: \.offset) { _, character in
                        titleText(String(character), size: extent, color: palette.bandTextColor)
                            .frame(width: bandWidth, height: extent)
                    }
                }
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(plan.chunks.enumerated()), id: \.offset) { _, chunk in
                        titleText(chunk, size: unit * 0.18, color: palette.bandTextColor)
                            .minimumScaleFactor(0.30)
                    }
                }
                .frame(width: max(size.height * 0.72, unit * 0.7))
                .rotationEffect(.degrees(-90))
            }
        }
        .frame(width: bandWidth, height: size.height)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: bandAlignment)
    }

    private func bilingualCross(size: CGSize) -> some View {
        let unit = min(size.width, size.height)
        return ZStack {
            VStack(alignment: .leading, spacing: -unit * 0.01) {
                ForEach(Array(plan.chunks.enumerated()), id: \.offset) { _, chunk in
                    titleText(chunk, size: unit * 0.20)
                        .minimumScaleFactor(0.30)
                }
            }
            .frame(width: size.width * 0.76, alignment: .leading)
            .position(x: size.width * 0.48, y: size.height * 0.46)
            if size.width >= 112 {
                Text(fixture.secondary)
                    .font(secondaryFont(size: unit * 0.052))
                    .tracking(unit * 0.006)
                    .foregroundStyle(palette.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.60)
                    .frame(width: size.width * 0.70)
                    .rotationEffect(plan.variation.isMultiple(of: 2) ? .degrees(-90) : .zero)
                    .position(
                        x: plan.variation.isMultiple(of: 2) ? size.width * 0.84 : size.width * 0.52,
                        y: plan.variation.isMultiple(of: 2) ? size.height * 0.50 : size.height * 0.72
                    )
            }
        }
    }

    private func rightToLeftBlock(size: CGSize) -> some View {
        let unit = min(size.width, size.height)
        return VStack(alignment: .leading, spacing: -unit * 0.018) {
            ForEach(Array(plan.chunks.enumerated()), id: \.offset) { _, chunk in
                titleText(chunk, size: unit * 0.21)
                    .minimumScaleFactor(0.30)
            }
        }
        .frame(width: size.width * 0.82, alignment: .leading)
        .position(x: size.width * 0.5, y: size.height * 0.45)
        .overlay(alignment: .bottomLeading) {
            Rectangle().fill(palette.accent)
                .frame(width: size.width * 0.4, height: max(2, unit * 0.025))
                .offset(y: size.height * 0.11)
        }
    }

    private func denseEditorial(size: CGSize) -> some View {
        let unit = min(size.width, size.height)
        return VStack(alignment: stackAlignment, spacing: unit * 0.006) {
            ForEach(Array(plan.chunks.enumerated()), id: \.offset) { index, chunk in
                titleText(chunk, size: unit * (index == 0 ? 0.14 : 0.115))
                    .foregroundStyle(index == 1 ? palette.accent : palette.titleColor)
                    .minimumScaleFactor(0.30)
                    .frame(maxWidth: .infinity, alignment: viewAlignment)
            }
        }
        .frame(width: size.width * 0.82, height: size.height * 0.68)
        .position(x: size.width * 0.5, y: size.height * 0.5)
    }

    private func secondaryLabel(size: CGSize) -> some View {
        let unit = min(size.width, size.height)
        let edge: Alignment = plan.variation.isMultiple(of: 2) ? .topTrailing : .bottomTrailing
        return Text(fixture.secondary)
            .font(secondaryFont(size: unit * 0.045))
            .tracking(unit * 0.005)
            .foregroundStyle(palette.accent)
            .lineLimit(1)
            .minimumScaleFactor(0.64)
            .frame(width: size.width * 0.70, alignment: .trailing)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: edge)
            .padding(.horizontal, size.width * 0.08)
            .padding(.vertical, size.height * 0.07)
    }

    private func titleText(_ string: String, size: CGFloat, color: Color? = nil) -> Text {
        Text(string)
            .font(titleFont(size: size))
            .foregroundColor(color ?? palette.titleColor)
    }

    private func titleFont(size: CGFloat) -> Font {
        ResearchFontRegistry.shared.swiftUIFont(
            axis: axis,
            serif: serifCandidate,
            script: researchScript(for: plan.language),
            size: size
        )
    }

    private func secondaryFont(size: CGFloat) -> Font {
        ResearchFontRegistry.shared.swiftUIFont(
            axis: axis,
            serif: serifCandidate,
            script: .latin,
            size: size
        )
    }

    private var stackAlignment: HorizontalAlignment {
        switch plan.alignment {
        case .leading: .leading
        case .center: .center
        case .trailing: .trailing
        }
    }

    private var viewAlignment: Alignment {
        switch plan.alignment {
        case .leading: .leading
        case .center: .center
        case .trailing: .trailing
        }
    }

    private var xPosition: CGFloat {
        switch plan.alignment {
        case .leading: 0.46
        case .center: 0.50
        case .trailing: 0.54
        }
    }

    private func visibleContentRect(in size: CGSize) -> CGRect {
        guard let visibleViewportAspectRatio,
              visibleViewportAspectRatio.isFinite,
              visibleViewportAspectRatio > 0 else {
            return CGRect(origin: .zero, size: size)
        }
        let sourceAspect = size.width / size.height
        if visibleViewportAspectRatio > sourceAspect {
            let height = size.width / visibleViewportAspectRatio
            return CGRect(x: 0, y: (size.height - height) / 2, width: size.width, height: height)
        }
        if visibleViewportAspectRatio < sourceAspect {
            let width = size.height * visibleViewportAspectRatio
            return CGRect(x: (size.width - width) / 2, y: 0, width: width, height: size.height)
        }
        return CGRect(origin: .zero, size: size)
    }
}

private struct ResearchDecorationField: View {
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

    private func motifGeometry(in size: CGSize) -> ResearchMotifGeometry {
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
        return ResearchMotifGeometry(path: local.applying(transform))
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

private struct ResearchMotifGeometry {
    let path: Path
}
