import Foundation

public enum PosterPaletteVersion: String, CaseIterable, Codable, Hashable, Sendable {
    case v1
    case v2

    /// v1 remains immutable for persisted exhibitions. New covers use the adopted layered v2.
    public static let current: PosterPaletteVersion = .v2
}

public enum PosterPaletteScheme: String, CaseIterable, Codable, Hashable, Sendable {
    case layeredV2
    case neutralLowChroma
    case neutralHighChroma
    case morandiV2
    case pastelV1

    public var displayName: String {
        switch self {
        case .layeredV2: "A · LAYERED GENERATOR V2"
        case .neutralLowChroma: "A1 · NEUTRAL C 0.005–0.015"
        case .neutralHighChroma: "A2 · NEUTRAL C 0.015–0.030"
        case .morandiV2: "B · MORANDI V2"
        case .pastelV1: "C · PASTEL V1 CONTROL"
        }
    }
}

public enum PosterPaletteLayer: String, CaseIterable, Codable, Hashable, Sendable {
    case shallow
    case medium
    case deep
}

public struct PosterPaletteBandDefinition: Hashable, Sendable {
    public let layer: PosterPaletteLayer
    public let saturationRange: ClosedRange<Double>
    public let brightnessRange: ClosedRange<Double>
    public let weight: Int

    public init(
        layer: PosterPaletteLayer,
        saturationRange: ClosedRange<Double>,
        brightnessRange: ClosedRange<Double>,
        weight: Int
    ) {
        precondition(weight > 0)
        self.layer = layer
        self.saturationRange = saturationRange
        self.brightnessRange = brightnessRange
        self.weight = weight
    }
}

public enum PosterHueExclusionDecision: String, Codable, Hashable, Sendable {
    case provisional
    case locked
}

public struct PosterLayerHueExclusionDefinition: Hashable, Sendable {
    public let layer: PosterPaletteLayer
    public let ranges: [ClosedRange<Double>]
    public let decision: PosterHueExclusionDecision

    public init(
        layer: PosterPaletteLayer,
        ranges: [ClosedRange<Double>],
        decision: PosterHueExclusionDecision
    ) {
        precondition(ranges.allSatisfy {
            0 <= $0.lowerBound && $0.lowerBound <= $0.upperBound && $0.upperBound <= 360
        })
        self.layer = layer
        self.ranges = ranges
        self.decision = decision
    }
}

/// The single adjustment surface for the layered color generator.
public struct PosterLayeredPaletteConfiguration: Hashable, Sendable {
    public let bands: [PosterPaletteBandDefinition]
    public let hueExclusions: [PosterLayerHueExclusionDefinition]
    public let toneOnToneTitleSaturationRange: ClosedRange<Double>
    public let toneOnToneTitleBrightnessRange: ClosedRange<Double>
    public let deepTitleSaturationRange: ClosedRange<Double>
    public let deepTitleBrightnessRange: ClosedRange<Double>

    public init(
        bands: [PosterPaletteBandDefinition],
        hueExclusions: [PosterLayerHueExclusionDefinition],
        toneOnToneTitleSaturationRange: ClosedRange<Double>,
        toneOnToneTitleBrightnessRange: ClosedRange<Double>,
        deepTitleSaturationRange: ClosedRange<Double>,
        deepTitleBrightnessRange: ClosedRange<Double>
    ) {
        precondition(!bands.isEmpty)
        precondition(Set(bands.map(\.layer)) == Set(hueExclusions.map(\.layer)))
        self.bands = bands
        self.hueExclusions = hueExclusions
        self.toneOnToneTitleSaturationRange = toneOnToneTitleSaturationRange
        self.toneOnToneTitleBrightnessRange = toneOnToneTitleBrightnessRange
        self.deepTitleSaturationRange = deepTitleSaturationRange
        self.deepTitleBrightnessRange = deepTitleBrightnessRange
    }

    public var totalWeight: Int {
        bands.reduce(0) { $0 + $1.weight }
    }

    public func band(forWeightedIndex index: Int) -> PosterPaletteBandDefinition {
        var remainder = index % totalWeight
        for band in bands {
            if remainder < band.weight { return band }
            remainder -= band.weight
        }
        return bands[bands.count - 1]
    }

    public func excludedHueRanges(for layer: PosterPaletteLayer) -> [ClosedRange<Double>] {
        hueExclusions.first { $0.layer == layer }?.ranges ?? []
    }

    public func containsExcludedHue(
        _ hueDegrees: Double,
        for layer: PosterPaletteLayer
    ) -> Bool {
        excludedHueRanges(for: layer).contains { $0.contains(hueDegrees) }
    }

    /// Half-open in intent; the tiny inset prevents a floating-point result from landing
    /// exactly on a closed excluded boundary while preserving the arc's visual measure.
    public func allowedHueArcs(for layer: PosterPaletteLayer) -> [ClosedRange<Double>] {
        let epsilon = 0.000_001
        let exclusions = excludedHueRanges(for: layer).sorted {
            ($0.lowerBound, $0.upperBound) < ($1.lowerBound, $1.upperBound)
        }
        var arcs: [ClosedRange<Double>] = []
        var cursor = 0.0
        for exclusion in exclusions {
            let upper = max(cursor, exclusion.lowerBound - epsilon)
            if upper > cursor { arcs.append(cursor...upper) }
            cursor = min(360, max(cursor, exclusion.upperBound + epsilon))
        }
        if cursor < 360 { arcs.append(cursor...360) }
        return arcs
    }

    public func totalAllowedHueDegrees(for layer: PosterPaletteLayer) -> Double {
        allowedHueArcs(for: layer).reduce(0) { $0 + $1.upperBound - $1.lowerBound }
    }

    /// Maps a uniform unit variate directly onto the concatenated allowed arcs. No retry,
    /// stepping, or system randomness is involved, so density remains uniform by construction.
    public func hue(onAllowedArcs unit: Double, for layer: PosterPaletteLayer) -> Double {
        let arcs = allowedHueArcs(for: layer)
        let total = totalAllowedHueDegrees(for: layer)
        precondition(!arcs.isEmpty && total > 0)
        var distance = min(max(unit, 0), Double(1).nextDown) * total
        for arc in arcs {
            let length = arc.upperBound - arc.lowerBound
            if distance < length {
                let result = arc.lowerBound + distance
                precondition(!containsExcludedHue(result, for: layer))
                return result
            }
            distance -= length
        }
        return arcs[arcs.count - 1].upperBound.nextDown
    }
}

public enum PosterPaletteV2Specification {
    public static let configuration = PosterLayeredPaletteConfiguration(
        bands: [
            PosterPaletteBandDefinition(
                layer: .shallow,
                saturationRange: 0.05...0.13,
                brightnessRange: 0.84...0.90,
                weight: 3
            ),
            PosterPaletteBandDefinition(
                layer: .medium,
                saturationRange: 0.14...0.30,
                brightnessRange: 0.60...0.76,
                weight: 2
            ),
            PosterPaletteBandDefinition(
                layer: .deep,
                saturationRange: 0.28...0.48,
                brightnessRange: 0.38...0.55,
                weight: 1
            ),
        ],
        hueExclusions: [
            PosterLayerHueExclusionDefinition(
                layer: .shallow,
                ranges: [50...130],
                decision: .locked
            ),
            // Human-approved per-layer yellow-green exclusions (2026-07-19).
            PosterLayerHueExclusionDefinition(
                layer: .medium,
                ranges: [45...75],
                decision: .locked
            ),
            PosterLayerHueExclusionDefinition(
                layer: .deep,
                ranges: [45...100],
                decision: .locked
            ),
        ],
        toneOnToneTitleSaturationRange: 0.30...0.40,
        toneOnToneTitleBrightnessRange: 0.15...0.25,
        deepTitleSaturationRange: 0.08...0.08,
        deepTitleBrightnessRange: 0.93...0.93
    )
}

public enum PosterInkMode: String, Codable, Hashable, Sendable {
    case dark
    case light
}

public struct PosterOKLCHRange: Hashable, Sendable {
    public let lightness: ClosedRange<Double>
    public let chroma: ClosedRange<Double>

    public init(
        lightness: ClosedRange<Double>,
        chroma: ClosedRange<Double>
    ) {
        self.lightness = lightness
        self.chroma = chroma
    }
}
