import Foundation

public enum PosterMotif: String, CaseIterable, Codable, Sendable {
    case none
    case circle
    case arc
    case quarterCircle
    case diagonalLine
    case colorBand
    case offsetFrame
    case concentricLines
}

public enum PosterPattern: String, CaseIterable, Codable, Sendable {
    case none
    case dotGrid
    case parallelLines
    case concentricRings
}

public enum PosterDecorationV1Specification {
    public static let sizeScaleRange = 0.40...1.10
    public static let positionRange = -0.12...1.12
    public static let rotationRange = -38.0...38.0
    public static let motifOpacityRange = 0.10...0.24
    public static let patternOpacityRange = 0.04...0.15
}

public struct PosterDecorationOpacities: Hashable, Sendable {
    public let motif: Double
    public let pattern: Double

    public init(motif: Double, pattern: Double) {
        self.motif = motif
        self.pattern = pattern
    }

    public var combined: Double {
        1 - (1 - motif) * (1 - pattern)
    }
}

public struct PosterDecorationPlan: Hashable, Codable, Sendable {
    public static let sizeScaleRange = PosterDecorationV1Specification.sizeScaleRange
    public static let positionRange = PosterDecorationV1Specification.positionRange
    public static let rotationRange = PosterDecorationV1Specification.rotationRange
    public static let motifOpacityRange = PosterDecorationV1Specification.motifOpacityRange
    public static let patternOpacityRange = PosterDecorationV1Specification.patternOpacityRange

    public let motif: PosterMotif
    public let pattern: PosterPattern
    public let sizeScale: Double
    public let positionX: Double
    public let positionY: Double
    public let rotationDegrees: Double
    public let motifOpacity: Double
    public let patternOpacity: Double

    public init(
        motif: PosterMotif,
        pattern: PosterPattern,
        sizeScale: Double,
        positionX: Double,
        positionY: Double,
        rotationDegrees: Double,
        motifOpacity: Double,
        patternOpacity: Double
    ) {
        self.motif = motif
        self.pattern = motif == .none ? .none : pattern
        self.sizeScale = Self.clamp(sizeScale, to: Self.sizeScaleRange)
        self.positionX = Self.clamp(positionX, to: Self.positionRange)
        self.positionY = Self.clamp(positionY, to: Self.positionRange)
        self.rotationDegrees = Self.clamp(rotationDegrees, to: Self.rotationRange)
        self.motifOpacity = motif == .none
            ? 0
            : Self.clamp(motifOpacity, to: Self.motifOpacityRange)
        self.patternOpacity = motif == .none || pattern == .none
            ? 0
            : Self.clamp(patternOpacity, to: Self.patternOpacityRange)
    }

    public static func generate(
        title: String,
        seed: Int = 0,
        paletteVersion: PosterPaletteVersion = .current
    ) -> PosterDecorationPlan {
        let motif: PosterMotif
        let pattern: PosterPattern
        switch paletteVersion {
        case .v1:
            let motifHash = PosterLayoutEngine.deterministicHash(
                title: title,
                seed: seed,
                salt: "motif"
            )
            let patternHash = PosterLayoutEngine.deterministicHash(
                title: title,
                seed: seed,
                salt: "pattern"
            )
            let motifs = PosterMotif.allCases
            let patterns = PosterPattern.allCases
            motif = motifs[Int((motifHash >>> 24) % UInt64(motifs.count))]
            pattern = motif == .none
                ? .none
                : patterns[Int((patternHash >>> 40) % UInt64(patterns.count))]
        case .v2:
            // Selection depends on a title-only stream, so palette rerolls cannot erase
            // or swap the texture family. Geometry still varies with title + seed below.
            let motifHash = PosterLayoutEngine.deterministicHash(
                title: title,
                seed: 0,
                salt: "v2-decoration-motif"
            )
            let patternHash = PosterLayoutEngine.deterministicHash(
                title: title,
                seed: 0,
                salt: "v2-decoration-pattern"
            )
            let motifs = PosterMotif.allCases.filter { $0 != .none }
            let patterns = PosterPattern.allCases.filter { $0 != .none }
            motif = motifs[Int((motifHash >>> 24) % UInt64(motifs.count))]
            pattern = patterns[Int((patternHash >>> 40) % UInt64(patterns.count))]
        }
        return PosterDecorationPlan(
            motif: motif,
            pattern: pattern,
            sizeScale: interpolate(
                sizeScaleRange,
                unit(title: title, seed: seed, salt: "motif-size")
            ),
            positionX: interpolate(
                positionRange,
                unit(title: title, seed: seed, salt: "motif-x")
            ),
            positionY: interpolate(
                positionRange,
                unit(title: title, seed: seed, salt: "motif-y")
            ),
            rotationDegrees: interpolate(
                rotationRange,
                unit(title: title, seed: seed, salt: "motif-rotation")
            ),
            motifOpacity: interpolate(
                motifOpacityRange,
                unit(title: title, seed: seed, salt: "motif-opacity")
            ),
            patternOpacity: interpolate(
                patternOpacityRange,
                unit(title: title, seed: seed, salt: "pattern-opacity")
            )
        )
    }

    /// We deliberately preserve the hashed position and lower visual energy instead of
    /// searching for a second location, so the same title and seed never jump composition.
    public func overlapAdjustedOpacities(overlapsTitle: Bool) -> PosterDecorationOpacities {
        let multiplier = overlapsTitle ? 0.5 : 1
        return PosterDecorationOpacities(
            motif: motifOpacity * multiplier,
            pattern: patternOpacity * multiplier
        )
    }

    public func overlapsTitle(
        layout: PosterTitleLayout,
        variation: Int,
        aspectRatio: PosterAspectRatio
    ) -> Bool {
        guard motif != .none else { return false }
        // Coordinates are normalized to the canvas. Motif size is width-relative,
        // so its normalized height changes with W/H. The square is conservative for
        // arcs, bands and lines and therefore never misses a possible text collision.
        let motifHeight = sizeScale * Double(aspectRatio.value)
        let motifBounds = CGRect(
            x: positionX - sizeScale / 2,
            y: positionY - motifHeight / 2,
            width: sizeScale,
            height: motifHeight
        )
        return motifBounds.intersects(
            PosterTitleGeometry.normalizedSafeRect(layout: layout, variation: variation)
        )
    }

    private static func unit(title: String, seed: Int, salt: String) -> Double {
        let hash = PosterLayoutEngine.deterministicHash(title: title, seed: seed, salt: salt)
        return (Double((hash >>> 16) & 0xFFFF) + 0.5) / 65_536.0
    }

    private static func interpolate(_ range: ClosedRange<Double>, _ fraction: Double) -> Double {
        range.lowerBound + (range.upperBound - range.lowerBound) * fraction
    }

    private static func clamp(_ value: Double, to range: ClosedRange<Double>) -> Double {
        min(range.upperBound, max(range.lowerBound, value))
    }

}
