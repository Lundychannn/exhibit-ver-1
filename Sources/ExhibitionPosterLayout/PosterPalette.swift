import CoreGraphics
import Foundation
import SwiftUI

public struct PosterHSB: Hashable, Sendable {
    public let hueDegrees: Double
    public let saturation: Double
    public let brightness: Double

    public init(hueDegrees: Double, saturation: Double, brightness: Double) {
        self.hueDegrees = hueDegrees
        self.saturation = saturation
        self.brightness = brightness
    }
}

public struct PosterOKLCH: Hashable, Sendable {
    public let lightness: Double
    public let chroma: Double
    public let hueDegrees: Double

    public init(lightness: Double, chroma: Double, hueDegrees: Double) {
        self.lightness = lightness
        self.chroma = chroma
        self.hueDegrees = hueDegrees
    }
}

/// Frozen constants for the B / Morandi winner. Never edit this branch in place;
/// future visual changes must introduce a new PosterPaletteVersion and specification.
public enum PosterPaletteV1Specification {
    public static let backgroundLightnessRange = 0.560_486_451_299_636_6...0.812_620_810_925_711_7
    public static let backgroundChromaRange = 0.040_873_453_235_768_686...0.079_797_131_951_222_36
    public static let hueAnchorDegrees: [Double] = [
        112, 128, 142.896_976_360_076_8, 158, 176,
        205, 225, 246.608_660_316_900_34, 266, 286,
    ]
    public static let hueJitterRange = -12.0...12.0
    public static let excludedHueRanges: [ClosedRange<Double>] = [72...108]
    public static let inkSwitchLightnessThreshold = 0.62
    public static let lightInkLightnessRange = 0.90...0.96
    public static let lightInkChromaRange = 0.008...0.018
    public static let darkInkLightnessRange = 0.18...0.28
    public static let darkInkChromaRange = 0.025...0.055
    public static let lightBackgroundDecorationContrastFraction = 0.50
    public static let lightBackgroundDecorationContrastFloor = 1.10
    public static let darkBackgroundDecorationContrastFraction = 0.55
    public static let darkBackgroundDecorationContrastFloor = 1.12
    public static let decorationLightnessStep = 0.10
    public static let maximumPatternOpacity = 0.15
}

public struct PosterPalette: Hashable, Sendable {
    public let background: Color
    public let titleColor: Color
    public let accent: Color
    public let anchorHueDegrees: Double?
    public let scheme: PosterPaletteScheme?
    public let inkMode: PosterInkMode
    public let paletteVersion: PosterPaletteVersion?
    public let layer: PosterPaletteLayer?
    public let sourceHueDegrees: Double?

    public static let curatedHueDegrees: [Double] = [8, 28, 45, 140, 168, 195, 215, 245, 285, 340]
    public static let hueJitterRange = -12.0...12.0

    // OKLCH is the production generator. The HSB S band remains a QA guard on its output.
    public static let mutedBackgroundSaturationRange = 0.06...0.16
    public static let mutedBackgroundBrightnessRange = 0.84...0.92
    public static let mutedTitleSaturationRange = 0.30...0.40
    public static let mutedTitleBrightnessRange = 0.15...0.25
    public static let mutedBackgroundLightnessRange = 0.886...0.894
    public static let mutedBackgroundChromaRange = 0.024...0.031
    public static let mutedTitleLightnessRange = 0.22...0.29
    public static let mutedTitleChromaRange = 0.035...0.065
    public static let decorationLightnessStep = 0.10
    public static let maximumPatternOpacity = 0.15
    public static let maximumDecorationContrastFraction = 0.5
    public static let minimumDecorationContrastRatio = 1.10

    public static let referenceSageHex = "#B3C9B1"
    public static let referenceBlueHex = "#4C79A1"
    public static let referenceSageOKLCH = PosterOKLCH(
        lightness: 0.812_620_810_925_711_7,
        chroma: 0.040_873_453_235_768_686,
        hueDegrees: 142.896_976_360_076_8
    )
    public static let referenceBlueOKLCH = PosterOKLCH(
        lightness: 0.560_486_451_299_636_6,
        chroma: 0.079_797_131_951_222_36,
        hueDegrees: 246.608_660_316_900_34
    )
    public static let v2BackgroundLightnessRange = PosterPaletteV1Specification.backgroundLightnessRange
    public static let v2MorandiChromaRange = PosterPaletteV1Specification.backgroundChromaRange
    public static let neutralLowChromaRange = 0.005...0.015
    public static let neutralHighChromaRange = 0.015...0.030
    public static let v2HueAnchorDegrees = PosterPaletteV1Specification.hueAnchorDegrees
    public static let v2ExcludedHueRanges = PosterPaletteV1Specification.excludedHueRanges
    public static let inkSwitchLightnessThreshold = PosterPaletteV1Specification.inkSwitchLightnessThreshold
    public static let lightInkLightnessRange = PosterPaletteV1Specification.lightInkLightnessRange
    public static let lightInkChromaRange = PosterPaletteV1Specification.lightInkChromaRange
    public static let darkInkLightnessRange = PosterPaletteV1Specification.darkInkLightnessRange
    public static let darkInkChromaRange = PosterPaletteV1Specification.darkInkChromaRange
    public static let darkBackgroundDecorationContrastFraction = PosterPaletteV1Specification.darkBackgroundDecorationContrastFraction
    public static let darkBackgroundDecorationContrastFloor = PosterPaletteV1Specification.darkBackgroundDecorationContrastFloor

    private let backgroundTone: PosterColorTone?
    private let titleTone: PosterColorTone?

    public init(
        background: Color,
        titleColor: Color,
        accent: Color? = nil
    ) {
        let backgroundTone = PosterColorTone(color: background)
        let requestedTitleTone = PosterColorTone(color: titleColor)
        let requestedInkMode = Self.inkMode(
            foreground: requestedTitleTone,
            background: backgroundTone
        )
        let adjustedTitleTone: PosterColorTone?
        if let backgroundTone, let requestedTitleTone {
            adjustedTitleTone = Self.adjusted(
                foreground: requestedTitleTone,
                background: backgroundTone,
                minimumContrast: 3.0,
                direction: requestedInkMode
            )
        } else {
            adjustedTitleTone = requestedTitleTone
        }
        let adjustedTitleColor = adjustedTitleTone?.color ?? titleColor
        self.background = background
        self.titleColor = adjustedTitleColor
        self.accent = accent ?? adjustedTitleColor
        self.anchorHueDegrees = nil
        self.scheme = nil
        self.inkMode = requestedInkMode
        self.paletteVersion = nil
        self.layer = nil
        self.sourceHueDegrees = nil
        self.backgroundTone = backgroundTone
        self.titleTone = adjustedTitleTone
    }

    private init(
        backgroundTone: PosterColorTone,
        titleTone requestedTitleTone: PosterColorTone,
        accent: Color?,
        anchorHueDegrees: Double?,
        scheme: PosterPaletteScheme,
        inkMode: PosterInkMode = .dark,
        paletteVersion: PosterPaletteVersion? = nil,
        layer: PosterPaletteLayer? = nil,
        sourceHueDegrees: Double? = nil
    ) {
        let adjustedTitleTone = Self.adjusted(
            foreground: requestedTitleTone,
            background: backgroundTone,
            minimumContrast: 3.0,
            direction: inkMode
        )
        self.background = backgroundTone.color
        self.titleColor = adjustedTitleTone.color
        self.accent = accent ?? adjustedTitleTone.color
        self.anchorHueDegrees = anchorHueDegrees
        self.scheme = scheme
        self.inkMode = inkMode
        self.paletteVersion = paletteVersion
        self.layer = layer
        self.sourceHueDegrees = sourceHueDegrees
        self.backgroundTone = backgroundTone
        self.titleTone = adjustedTitleTone
    }

    public static func mutedPalette(
        title: String,
        seed: Int = 0,
        paletteVersion: PosterPaletteVersion = .current,
        accent: Color? = nil
    ) -> PosterPalette {
        switch paletteVersion {
        case .v1:
            return comparisonPalette(
                title: title,
                seed: seed,
                scheme: .morandiV2,
                accent: accent,
                paletteVersion: .v1
            )
        case .v2:
            return layeredPalette(
                title: title,
                seed: seed,
                accent: accent
            )
        }
    }

    public static func layeredPalette(
        title: String,
        seed: Int = 0,
        accent: Color? = nil
    ) -> PosterPalette {
        let configuration = PosterPaletteV2Specification.configuration
        let hash = PosterLayoutEngine.deterministicHash(
            title: title,
            seed: seed,
            salt: "v2-layered-palette"
        )
        let weightedIndex = Int(
            splitMix64(hash ^ 0x243F_6A88_85A3_08D3) % UInt64(configuration.totalWeight)
        )
        let band = configuration.band(forWeightedIndex: weightedIndex)
        let hueDegrees = configuration.hue(
            onAllowedArcs: mixedUnit(hash, stream: 0x9589_9566_AA2A_535C),
            for: band.layer
        )
        let backgroundTone = PosterColorTone(
            hue: hueDegrees / 360,
            saturation: interpolate(
                band.saturationRange,
                mixedUnit(hash, stream: 0xA409_3822_299F_31D0)
            ),
            brightness: interpolate(
                band.brightnessRange,
                mixedUnit(hash, stream: 0x082E_FA98_EC4E_6C89)
            )
        )
        let inkMode: PosterInkMode = band.layer == .deep ? .light : .dark
        let titleSaturationRange = band.layer == .deep
            ? configuration.deepTitleSaturationRange
            : configuration.toneOnToneTitleSaturationRange
        let titleBrightnessRange = band.layer == .deep
            ? configuration.deepTitleBrightnessRange
            : configuration.toneOnToneTitleBrightnessRange
        let titleTone = PosterColorTone(
            hue: hueDegrees / 360,
            saturation: interpolate(
                titleSaturationRange,
                mixedUnit(hash, stream: 0x4528_21E6_38D0_1377)
            ),
            brightness: interpolate(
                titleBrightnessRange,
                mixedUnit(hash, stream: 0xBE54_66CF_34E9_0C6C)
            )
        )
        return PosterPalette(
            backgroundTone: backgroundTone,
            titleTone: titleTone,
            accent: accent,
            anchorHueDegrees: nil,
            scheme: .layeredV2,
            inkMode: inkMode,
            paletteVersion: .v2,
            layer: band.layer,
            sourceHueDegrees: hueDegrees
        )
    }

    private static func pastelControlPalette(
        title: String,
        seed: Int = 0,
        accent: Color? = nil
    ) -> PosterPalette {
        let hash = PosterLayoutEngine.deterministicHash(title: title, seed: seed)
        let anchor = curatedHueDegrees[Int(hash % UInt64(curatedHueDegrees.count))]
        let hueDegrees = jitteredHue(
            anchor: anchor,
            unit: deterministicUnit(title: title, seed: seed, salt: "palette-hue-jitter")
        )
        let backgroundTone = PosterColorTone(
            oklch: PosterOKLCH(
                lightness: interpolate(
                    mutedBackgroundLightnessRange,
                    deterministicUnit(title: title, seed: seed, salt: "palette-background-l")
                ),
                chroma: interpolate(
                    mutedBackgroundChromaRange,
                    deterministicUnit(title: title, seed: seed, salt: "palette-background-c")
                ),
                hueDegrees: hueDegrees
            )
        )
        let titleTone = PosterColorTone(
            oklch: PosterOKLCH(
                lightness: interpolate(
                    mutedTitleLightnessRange,
                    deterministicUnit(title: title, seed: seed, salt: "palette-title-l")
                ),
                chroma: interpolate(
                    mutedTitleChromaRange,
                    deterministicUnit(title: title, seed: seed, salt: "palette-title-c")
                ),
                hueDegrees: hueDegrees
            )
        )
        return PosterPalette(
            backgroundTone: backgroundTone,
            titleTone: titleTone,
            accent: accent,
            anchorHueDegrees: anchor,
            scheme: .pastelV1,
            sourceHueDegrees: hueDegrees
        )
    }

    public static func comparisonPalette(
        title: String,
        seed: Int = 0,
        scheme: PosterPaletteScheme,
        accent: Color? = nil,
        paletteVersion: PosterPaletteVersion? = nil
    ) -> PosterPalette {
        if scheme == .layeredV2 {
            return layeredPalette(title: title, seed: seed, accent: accent)
        }
        guard scheme != .pastelV1 else {
            return pastelControlPalette(title: title, seed: seed, accent: accent)
        }
        let hash = PosterLayoutEngine.deterministicHash(title: title, seed: seed)
        let anchor = v2HueAnchorDegrees[Int(hash % UInt64(v2HueAnchorDegrees.count))]
        let hueDegrees = jitteredV2Hue(
            anchor: anchor,
            unit: deterministicUnit(title: title, seed: seed, salt: "v2-palette-hue-jitter")
        )
        let backgroundLightness = interpolate(
            v2BackgroundLightnessRange,
            deterministicUnit(title: title, seed: seed, salt: "v2-palette-background-l")
        )
        let chromaRange: ClosedRange<Double>
        switch scheme {
        case .layeredV2:
            preconditionFailure("layeredV2 is handled before single-band generation")
        case .neutralLowChroma:
            chromaRange = neutralLowChromaRange
        case .neutralHighChroma:
            chromaRange = neutralHighChromaRange
        case .morandiV2:
            chromaRange = v2MorandiChromaRange
        case .pastelV1:
            preconditionFailure("pastelV1 is handled before v2 palette generation")
        }
        let backgroundTone = PosterColorTone(
            oklch: PosterOKLCH(
                lightness: backgroundLightness,
                chroma: interpolate(
                    chromaRange,
                    deterministicUnit(title: title, seed: seed, salt: "v2-palette-background-c")
                ),
                hueDegrees: hueDegrees
            )
        )
        let inkMode: PosterInkMode = backgroundTone.oklch.lightness < inkSwitchLightnessThreshold
            ? .light
            : .dark
        let titleLightnessRange = inkMode == .light
            ? lightInkLightnessRange
            : darkInkLightnessRange
        let titleChromaRange = inkMode == .light
            ? lightInkChromaRange
            : darkInkChromaRange
        let titleTone = PosterColorTone(
            oklch: PosterOKLCH(
                lightness: interpolate(
                    titleLightnessRange,
                    deterministicUnit(title: title, seed: seed, salt: "v2-palette-title-l")
                ),
                chroma: interpolate(
                    titleChromaRange,
                    deterministicUnit(title: title, seed: seed, salt: "v2-palette-title-c")
                ),
                hueDegrees: hueDegrees
            )
        )
        return PosterPalette(
            backgroundTone: backgroundTone,
            titleTone: titleTone,
            accent: accent,
            anchorHueDegrees: anchor,
            scheme: scheme,
            inkMode: inkMode,
            paletteVersion: paletteVersion,
            sourceHueDegrees: hueDegrees
        )
    }

    /// A deliberately more saturated comparison generator retained for visual QA.
    public static func saturatedComparisonPalette(
        title: String,
        seed: Int = 0,
        accent: Color? = nil
    ) -> PosterPalette {
        let hash = PosterLayoutEngine.deterministicHash(title: title, seed: seed)
        let anchor = curatedHueDegrees[Int(hash % UInt64(curatedHueDegrees.count))]
        let hueDegrees = jitteredHue(
            anchor: anchor,
            unit: deterministicUnit(title: title, seed: seed, salt: "palette-hue-jitter")
        )
        let hue = hueDegrees / 360.0
        return PosterPalette(
            backgroundTone: PosterColorTone(
                hue: hue,
                saturation: interpolate(
                    0.56...0.76,
                    deterministicUnit(title: title, seed: seed, salt: "comparison-background-s")
                ),
                brightness: interpolate(
                    0.74...0.90,
                    deterministicUnit(title: title, seed: seed, salt: "comparison-background-b")
                )
            ),
            titleTone: PosterColorTone(
                hue: hue,
                saturation: interpolate(
                    0.36...0.52,
                    deterministicUnit(title: title, seed: seed, salt: "comparison-title-s")
                ),
                brightness: interpolate(
                    0.09...0.20,
                    deterministicUnit(title: title, seed: seed, salt: "comparison-title-b")
                )
            ),
            accent: accent,
            anchorHueDegrees: anchor,
            scheme: .pastelV1,
            sourceHueDegrees: hueDegrees
        )
    }

    public static func measuredOKLCH(hex: String) -> PosterOKLCH? {
        let value = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard value.count == 6, let packed = UInt64(value, radix: 16) else { return nil }
        return PosterColorTone(
            red: Double((packed >>> 16) & 0xFF) / 255,
            green: Double((packed >>> 8) & 0xFF) / 255,
            blue: Double(packed & 0xFF) / 255
        ).oklch
    }

    public var backgroundHSB: PosterHSB? { backgroundTone?.hsb }
    public var titleHSB: PosterHSB? { titleTone?.hsb }
    public var backgroundOKLCH: PosterOKLCH? { backgroundTone?.oklch }
    public var titleOKLCH: PosterOKLCH? { titleTone?.oklch }

    public var metadataColor: Color {
        guard let backgroundTone, let titleTone else { return titleColor }
        let requested = Self.adjusted(
            foreground: titleTone,
            background: backgroundTone,
            minimumContrast: 4.5,
            direction: inkMode
        )
        if Self.contrastRatio(between: backgroundTone, and: requested) >= 4.5 {
            return requested.color
        }
        return Self.adjusted(
            foreground: Self.oppositeMetadataTone(
                background: backgroundTone,
                requestedMode: inkMode
            ),
            background: backgroundTone,
            minimumContrast: 4.5,
            direction: inkMode == .light ? .dark : .light
        ).color
    }

    public var decorationColor: Color {
        decorationTone?.color ?? titleColor.opacity(0.12)
    }

    public var decorationHSB: PosterHSB? { decorationTone?.hsb }
    public var decorationOKLCH: PosterOKLCH? { decorationTone?.oklch }

    public var bandColor: Color { titleColor }
    public var bandTextColor: Color { background }

    public var titleContrastRatio: Double? {
        guard let backgroundTone, let titleTone else { return nil }
        return Self.contrastRatio(between: backgroundTone, and: titleTone)
    }

    public var metadataContrastRatio: Double? {
        guard let backgroundTone, let titleTone else { return nil }
        let metadataTone = Self.adjusted(
            foreground: titleTone,
            background: backgroundTone,
            minimumContrast: 4.5,
            direction: inkMode
        )
        if Self.contrastRatio(between: backgroundTone, and: metadataTone) >= 4.5 {
            return Self.contrastRatio(between: backgroundTone, and: metadataTone)
        }
        let fallback = Self.adjusted(
            foreground: Self.oppositeMetadataTone(
                background: backgroundTone,
                requestedMode: inkMode
            ),
            background: backgroundTone,
            minimumContrast: 4.5,
            direction: inkMode == .light ? .dark : .light
        )
        return Self.contrastRatio(between: backgroundTone, and: fallback)
    }

    public var backgroundRelativeLuminance: Double? {
        backgroundTone?.relativeLuminance
    }

    public var decorationContrastLimit: Double? {
        titleContrastRatio.map { max(1, $0 * decorationContrastFraction) }
    }

    public var decorationContrastFloor: Double {
        inkMode == .light
            ? Self.darkBackgroundDecorationContrastFloor
            : Self.minimumDecorationContrastRatio
    }

    public var hueDegrees: Double? { sourceHueDegrees ?? backgroundOKLCH?.hueDegrees }

    public func decorationContrastRatio(opacity: Double) -> Double? {
        guard let backgroundTone, let decorationTone else { return nil }
        let composite = decorationTone.composited(
            over: backgroundTone,
            opacity: min(1, max(0, opacity))
        )
        return Self.contrastRatio(between: backgroundTone, and: composite)
    }

    public func resolvedDecorationOpacities(
        motif desiredMotif: Double,
        pattern desiredPattern: Double
    ) -> PosterDecorationOpacities {
        let maximum = maximumDecorationOpacity
        let minimum = desiredMotif > 0 ? minimumDecorationOpacity : 0
        var motif = min(maximum, min(1, max(0, desiredMotif)))
        let requestedPattern = min(Self.maximumPatternOpacity, max(0, desiredPattern))
        let remainingOverlay: Double
        if motif >= 1 {
            remainingOverlay = 0
        } else {
            remainingOverlay = max(0, (maximum - motif) / (1 - motif))
        }
        let pattern = min(requestedPattern, remainingOverlay)
        let combined = 1 - (1 - motif) * (1 - pattern)
        if combined < minimum, pattern < 1 {
            motif = min(maximum, max(motif, (minimum - pattern) / (1 - pattern)))
        }
        return PosterDecorationOpacities(motif: motif, pattern: pattern)
    }

    public func gradientEndColor(brightnessDelta: Double) -> Color {
        guard let backgroundTone else { return background }
        return backgroundTone.withLightness(
            backgroundTone.oklch.lightness + brightnessDelta
        ).color
    }

    public static func color(oklch: PosterOKLCH) -> Color {
        PosterColorTone(oklch: oklch).color
    }

    static func paletteForExtremes(
        hueDegrees: Double,
        backgroundSaturation: Double,
        backgroundBrightness: Double,
        titleSaturation: Double,
        titleBrightness: Double
    ) -> PosterPalette {
        let hue = hueDegrees / 360.0
        return PosterPalette(
            backgroundTone: PosterColorTone(
                hue: hue,
                saturation: backgroundSaturation,
                brightness: backgroundBrightness
            ),
            titleTone: PosterColorTone(
                hue: hue,
                saturation: titleSaturation,
                brightness: titleBrightness
            ),
            accent: nil,
            anchorHueDegrees: hueDegrees,
            scheme: .pastelV1,
            sourceHueDegrees: hueDegrees
        )
    }

    static func paletteForConvergenceTest(
        background: PosterOKLCH,
        requestedTitle: PosterOKLCH,
        inkMode: PosterInkMode
    ) -> PosterPalette {
        PosterPalette(
            backgroundTone: PosterColorTone(oklch: background),
            titleTone: PosterColorTone(oklch: requestedTitle),
            accent: nil,
            anchorHueDegrees: background.hueDegrees,
            scheme: .morandiV2,
            inkMode: inkMode,
            sourceHueDegrees: background.hueDegrees
        )
    }

    static func jitteredHue(anchor: Double, unit: Double) -> Double {
        let allowedRange: ClosedRange<Double>
        switch anchor {
        case 45:
            allowedRange = (anchor + hueJitterRange.lowerBound)...49.999
        case 140:
            allowedRange = 130.001...(anchor + hueJitterRange.upperBound)
        default:
            allowedRange = (anchor + hueJitterRange.lowerBound)...(anchor + hueJitterRange.upperBound)
        }
        var result = interpolate(allowedRange, unit)
        while result < 0 { result += 360 }
        while result >= 360 { result -= 360 }
        return result
    }

    static func jitteredV2Hue(anchor: Double, unit: Double) -> Double {
        var allowedRange = (anchor + hueJitterRange.lowerBound)...(anchor + hueJitterRange.upperBound)
        for excluded in v2ExcludedHueRanges where allowedRange.overlaps(excluded) {
            if anchor > excluded.upperBound {
                allowedRange = (excluded.upperBound + 0.001)...allowedRange.upperBound
            } else if anchor < excluded.lowerBound {
                allowedRange = allowedRange.lowerBound...(excluded.lowerBound - 0.001)
            }
        }
        var result = interpolate(allowedRange, unit)
        while result < 0 { result += 360 }
        while result >= 360 { result -= 360 }
        return result
    }

    private var decorationTone: PosterColorTone? {
        guard let backgroundTone else { return nil }
        let delta = inkMode == .light
            ? Self.decorationLightnessStep
            : -Self.decorationLightnessStep
        return backgroundTone.withLightness(backgroundTone.oklch.lightness + delta)
    }

    private var decorationContrastFraction: Double {
        inkMode == .light
            ? Self.darkBackgroundDecorationContrastFraction
            : Self.maximumDecorationContrastFraction
    }

    private var maximumDecorationOpacity: Double {
        guard let limit = decorationContrastLimit else { return 0 }
        var low = 0.0
        var high = 1.0
        for _ in 0..<32 {
            let candidate = (low + high) / 2
            if (decorationContrastRatio(opacity: candidate) ?? .infinity) <= limit {
                low = candidate
            } else {
                high = candidate
            }
        }
        return low
    }

    private var minimumDecorationOpacity: Double {
        guard (decorationContrastRatio(opacity: 1) ?? 1) >= decorationContrastFloor else {
            return 1
        }
        var low = 0.0
        var high = 1.0
        for _ in 0..<32 {
            let candidate = (low + high) / 2
            if (decorationContrastRatio(opacity: candidate) ?? 1) >= decorationContrastFloor {
                high = candidate
            } else {
                low = candidate
            }
        }
        return high
    }

    private static func adjusted(
        foreground: PosterColorTone,
        background: PosterColorTone,
        minimumContrast: Double,
        direction: PosterInkMode = .dark
    ) -> PosterColorTone {
        var candidate = foreground
        var iterations = 0
        while contrastRatio(between: background, and: candidate) + 0.000_001 < minimumContrast,
              iterations < 40 {
            let nextLightness = direction == .light
                ? min(1, candidate.oklch.lightness + 0.03)
                : max(0, candidate.oklch.lightness - 0.03)
            if abs(nextLightness - candidate.oklch.lightness) < 0.000_001 { break }
            candidate = candidate.withLightness(nextLightness)
            iterations += 1
        }
        return candidate
    }

    private static func inkMode(
        foreground: PosterColorTone?,
        background: PosterColorTone?
    ) -> PosterInkMode {
        guard let foreground, let background else { return .dark }
        return foreground.oklch.lightness >= background.oklch.lightness ? .light : .dark
    }

    private static func oppositeMetadataTone(
        background: PosterColorTone,
        requestedMode: PosterInkMode
    ) -> PosterColorTone {
        PosterColorTone(
            oklch: PosterOKLCH(
                lightness: requestedMode == .light ? 0.22 : 0.96,
                chroma: min(0.018, background.oklch.chroma),
                hueDegrees: background.oklch.hueDegrees
            )
        )
    }

    private static func contrastRatio(
        between first: PosterColorTone,
        and second: PosterColorTone
    ) -> Double {
        let firstLuminance = first.relativeLuminance
        let secondLuminance = second.relativeLuminance
        return (max(firstLuminance, secondLuminance) + 0.05)
            / (min(firstLuminance, secondLuminance) + 0.05)
    }

    private static func deterministicUnit(title: String, seed: Int, salt: String) -> Double {
        let hash = PosterLayoutEngine.deterministicHash(title: title, seed: seed, salt: salt)
        return bitUnit(hash, shift: 16, mask: 0xFFFF, denominator: 65_536)
    }

    /// SplitMix64's finalizer gives every palette stream a deterministic avalanche before
    /// extraction. This breaks correlations between FNV bit positions and title structure.
    static func splitMix64(_ value: UInt64) -> UInt64 {
        var result = value &+ 0x9E37_79B9_7F4A_7C15
        result = (result ^ (result >>> 30)) &* 0xBF58_476D_1CE4_E5B9
        result = (result ^ (result >>> 27)) &* 0x94D0_49BB_1331_11EB
        return result ^ (result >>> 31)
    }

    static func mixedUnit(_ hash: UInt64, stream: UInt64) -> Double {
        let mixed = splitMix64(hash ^ stream)
        let significand = mixed >>> 11
        return (Double(significand) + 0.5) / 9_007_199_254_740_992.0
    }

    private static func bitUnit(
        _ hash: UInt64,
        shift: Int,
        mask: UInt64,
        denominator: Double
    ) -> Double {
        (Double((hash >>> shift) & mask) + 0.5) / denominator
    }

    private static func interpolate(_ range: ClosedRange<Double>, _ fraction: Double) -> Double {
        range.lowerBound + (range.upperBound - range.lowerBound) * fraction
    }
}

private struct PosterColorTone: Hashable, Sendable {
    let hue: Double
    let saturation: Double
    let brightness: Double
    let opacity: Double

    init(hue: Double, saturation: Double, brightness: Double, opacity: Double = 1) {
        self.hue = Self.wrappedHue(hue)
        self.saturation = Self.clamp(saturation)
        self.brightness = Self.clamp(brightness)
        self.opacity = Self.clamp(opacity)
    }

    init(red: Double, green: Double, blue: Double, opacity: Double = 1) {
        let maximum = max(red, green, blue)
        let minimum = min(red, green, blue)
        let delta = maximum - minimum
        let hue: Double
        if delta == 0 {
            hue = 0
        } else if maximum == red {
            hue = ((green - blue) / delta).truncatingRemainder(dividingBy: 6) / 6
        } else if maximum == green {
            hue = (((blue - red) / delta) + 2) / 6
        } else {
            hue = (((red - green) / delta) + 4) / 6
        }
        self.init(
            hue: hue,
            saturation: maximum == 0 ? 0 : delta / maximum,
            brightness: maximum,
            opacity: opacity
        )
    }

    init(oklch: PosterOKLCH, opacity: Double = 1) {
        let lightness = Self.clamp(oklch.lightness)
        let hueDegrees = Self.wrappedHue(oklch.hueDegrees / 360) * 360
        let requestedChroma = max(0, oklch.chroma)
        let requestedRGB = Self.sRGB(
            lightness: lightness,
            chroma: requestedChroma,
            hueDegrees: hueDegrees
        )
        let rgb: (red: Double, green: Double, blue: Double)
        if Self.isInGamut(requestedRGB) {
            rgb = requestedRGB
        } else {
            var low = 0.0
            var high = requestedChroma
            var candidate = Self.sRGB(
                lightness: lightness,
                chroma: 0,
                hueDegrees: hueDegrees
            )
            for _ in 0..<28 {
                let chroma = (low + high) / 2
                let test = Self.sRGB(
                    lightness: lightness,
                    chroma: chroma,
                    hueDegrees: hueDegrees
                )
                if Self.isInGamut(test) {
                    low = chroma
                    candidate = test
                } else {
                    high = chroma
                }
            }
            rgb = candidate
        }
        self.init(
            red: Self.clamp(rgb.red),
            green: Self.clamp(rgb.green),
            blue: Self.clamp(rgb.blue),
            opacity: opacity
        )
    }

    init?(color: Color) {
        let resolved = color.resolve(in: EnvironmentValues()).cgColor
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let converted = resolved.converted(to: colorSpace, intent: .defaultIntent, options: nil),
              let components = converted.components else {
            return nil
        }
        if components.count >= 4 {
            self.init(
                red: Double(components[0]),
                green: Double(components[1]),
                blue: Double(components[2]),
                opacity: Double(components[3])
            )
        } else if components.count == 2 {
            let value = Double(components[0])
            self.init(red: value, green: value, blue: value, opacity: Double(components[1]))
        } else {
            return nil
        }
    }

    var color: Color {
        Color(hue: hue, saturation: saturation, brightness: brightness, opacity: opacity)
    }

    var hsb: PosterHSB {
        PosterHSB(hueDegrees: hue * 360, saturation: saturation, brightness: brightness)
    }

    var oklch: PosterOKLCH {
        let rgb = rgbComponents
        let linearRed = Self.linearized(rgb.red)
        let linearGreen = Self.linearized(rgb.green)
        let linearBlue = Self.linearized(rgb.blue)
        let l = 0.412_221_470_8 * linearRed
            + 0.536_332_536_3 * linearGreen
            + 0.051_445_992_9 * linearBlue
        let m = 0.211_903_498_2 * linearRed
            + 0.680_699_545_1 * linearGreen
            + 0.107_396_956_6 * linearBlue
        let s = 0.088_302_461_9 * linearRed
            + 0.281_718_837_6 * linearGreen
            + 0.629_978_700_5 * linearBlue
        let cubeRootL = Self.cubeRoot(l)
        let cubeRootM = Self.cubeRoot(m)
        let cubeRootS = Self.cubeRoot(s)
        let lightness = 0.210_454_255_3 * cubeRootL
            + 0.793_617_785 * cubeRootM
            - 0.004_072_046_8 * cubeRootS
        let a = 1.977_998_495_1 * cubeRootL
            - 2.428_592_205 * cubeRootM
            + 0.450_593_709_9 * cubeRootS
        let b = 0.025_904_037_1 * cubeRootL
            + 0.782_771_766_2 * cubeRootM
            - 0.808_675_766 * cubeRootS
        var hueDegrees = atan2(b, a) * 180 / .pi
        if hueDegrees < 0 { hueDegrees += 360 }
        return PosterOKLCH(
            lightness: lightness,
            chroma: hypot(a, b),
            hueDegrees: hueDegrees
        )
    }

    var relativeLuminance: Double {
        let rgb = rgbComponents
        func linear(_ component: Double) -> Double {
            component <= 0.04045
                ? component / 12.92
                : pow((component + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(rgb.red)
            + 0.7152 * linear(rgb.green)
            + 0.0722 * linear(rgb.blue)
    }

    func withBrightness(_ value: Double) -> PosterColorTone {
        PosterColorTone(hue: hue, saturation: saturation, brightness: value, opacity: opacity)
    }

    func withLightness(_ value: Double) -> PosterColorTone {
        PosterColorTone(
            oklch: PosterOKLCH(
                lightness: value,
                chroma: oklch.chroma,
                hueDegrees: oklch.hueDegrees
            ),
            opacity: opacity
        )
    }

    func composited(over background: PosterColorTone, opacity: Double) -> PosterColorTone {
        let foregroundRGB = rgbComponents
        let backgroundRGB = background.rgbComponents
        let alpha = Self.clamp(opacity)
        return PosterColorTone(
            red: foregroundRGB.red * alpha + backgroundRGB.red * (1 - alpha),
            green: foregroundRGB.green * alpha + backgroundRGB.green * (1 - alpha),
            blue: foregroundRGB.blue * alpha + backgroundRGB.blue * (1 - alpha)
        )
    }

    private var rgbComponents: (red: Double, green: Double, blue: Double) {
        let chroma = brightness * saturation
        let sector = hue * 6
        let intermediate = chroma * (1 - abs(sector.truncatingRemainder(dividingBy: 2) - 1))
        let base: (Double, Double, Double)
        switch sector {
        case 0..<1: base = (chroma, intermediate, 0)
        case 1..<2: base = (intermediate, chroma, 0)
        case 2..<3: base = (0, chroma, intermediate)
        case 3..<4: base = (0, intermediate, chroma)
        case 4..<5: base = (intermediate, 0, chroma)
        default: base = (chroma, 0, intermediate)
        }
        let match = brightness - chroma
        return (base.0 + match, base.1 + match, base.2 + match)
    }

    private static func sRGB(
        lightness: Double,
        chroma: Double,
        hueDegrees: Double
    ) -> (red: Double, green: Double, blue: Double) {
        let hueRadians = hueDegrees * .pi / 180
        let a = chroma * cos(hueRadians)
        let b = chroma * sin(hueRadians)
        let lPrime = lightness + 0.396_337_777_4 * a + 0.215_803_757_3 * b
        let mPrime = lightness - 0.105_561_345_8 * a - 0.063_854_172_8 * b
        let sPrime = lightness - 0.089_484_177_5 * a - 1.291_485_548 * b
        let l = lPrime * lPrime * lPrime
        let m = mPrime * mPrime * mPrime
        let s = sPrime * sPrime * sPrime
        let linearRed = 4.076_741_662_1 * l - 3.307_711_591_3 * m + 0.230_969_929_2 * s
        let linearGreen = -1.268_438_004_6 * l + 2.609_757_401_1 * m - 0.341_319_396_5 * s
        let linearBlue = -0.004_196_086_3 * l - 0.703_418_614_7 * m + 1.707_614_701 * s
        return (
            Self.companded(linearRed),
            Self.companded(linearGreen),
            Self.companded(linearBlue)
        )
    }

    private static func isInGamut(
        _ rgb: (red: Double, green: Double, blue: Double)
    ) -> Bool {
        (0...1).contains(rgb.red)
            && (0...1).contains(rgb.green)
            && (0...1).contains(rgb.blue)
    }

    private static func linearized(_ component: Double) -> Double {
        component <= 0.040_45
            ? component / 12.92
            : pow((component + 0.055) / 1.055, 2.4)
    }

    private static func companded(_ component: Double) -> Double {
        component <= 0.003_130_8
            ? 12.92 * component
            : 1.055 * pow(component, 1 / 2.4) - 0.055
    }

    private static func cubeRoot(_ value: Double) -> Double {
        value >= 0 ? pow(value, 1 / 3) : -pow(-value, 1 / 3)
    }

    private static func wrappedHue(_ value: Double) -> Double {
        var result = value.truncatingRemainder(dividingBy: 1)
        if result < 0 { result += 1 }
        return result
    }

    private static func clamp(_ value: Double) -> Double {
        min(1, max(0, value))
    }
}
