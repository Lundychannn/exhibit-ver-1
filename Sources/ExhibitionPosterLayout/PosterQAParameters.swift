import Foundation

public struct PosterQAParameters: Sendable {
    public let id: Int
    public let seed: Int
    public let palette: PosterPalette
    public let decoration: PosterDecorationPlan
    public let plan: PosterLayoutPlan
    public let aspectRatio: PosterAspectRatio

    public init(
        id: Int,
        seed: Int,
        palette: PosterPalette,
        decoration: PosterDecorationPlan,
        plan: PosterLayoutPlan,
        aspectRatio: PosterAspectRatio
    ) {
        self.id = id
        self.seed = seed
        self.palette = palette
        self.decoration = decoration
        self.plan = plan
        self.aspectRatio = aspectRatio
    }

    public var resolvedOpacities: PosterDecorationOpacities {
        let desired = decoration.overlapAdjustedOpacities(overlapsTitle: overlapsTitle)
        return palette.resolvedDecorationOpacities(
            motif: desired.motif,
            pattern: desired.pattern
        )
    }

    public var overlapsTitle: Bool {
        decoration.overlapsTitle(
            layout: plan.layout,
            variation: plan.variation,
            aspectRatio: aspectRatio
        )
    }

    public var formattedLines: [String] {
        guard let hsb = palette.backgroundHSB,
              let oklch = palette.backgroundOKLCH else {
            return ["#\(id) injected palette", plan.layout.rawValue, "seed \(seed)"]
        }
        return [
            String(
                format: "#%02d H%05.1f L%.3f C%.3f · A%.0f",
                id,
                oklch.hueDegrees,
                oklch.lightness,
                oklch.chroma,
                palette.anchorHueDegrees ?? -1
            ),
            String(
                format: "%@/%@ · %@[%@]/%@ · S%.3f B%.3f · z%.2f",
                decoration.motif.rawValue,
                decoration.pattern.rawValue,
                palette.scheme?.rawValue ?? "injected",
                palette.layer?.rawValue ?? "single",
                palette.inkMode.rawValue,
                hsb.saturation,
                hsb.brightness,
                decoration.sizeScale
            ),
            String(
                format: "%@%@ · x%+.2f y%+.2f r%+.0f · α%.3f/%.3f · C%.2f · s%d",
                plan.layout.rawValue,
                overlapsTitle ? "·OVR" : "",
                decoration.positionX,
                decoration.positionY,
                decoration.rotationDegrees,
                resolvedOpacities.motif,
                resolvedOpacities.pattern,
                palette.titleContrastRatio ?? 0,
                seed
            ),
        ]
    }
}
