import Foundation

public struct PosterPresentationPaletteInput: Hashable, Sendable {
    public let title: String
    public let seed: Int

    public init(title: String, seed: Int) {
        self.title = title
        self.seed = seed
    }
}

public struct PosterPresentationPaletteResult: Hashable, Sendable {
    public let input: PosterPresentationPaletteInput
    public let paletteSeed: Int
    public let rerollCount: Int
    public let palette: PosterPalette

    public init(
        input: PosterPresentationPaletteInput,
        paletteSeed: Int,
        rerollCount: Int,
        palette: PosterPalette
    ) {
        self.input = input
        self.paletteSeed = paletteSeed
        self.rerollCount = rerollCount
        self.palette = palette
    }
}

/// Sequence-only color collision avoidance. It never changes persisted seeds and is not
/// called by PosterPalette, so individual palette generation remains a pure function.
public enum PosterPresentationPaletteResolver {
    public static let minimumSameLayerHueDistance = 25.0
    public static let rerollStride = 7_919
    public static let maximumRerollCount = 3

    public static func resolve(
        _ inputs: [PosterPresentationPaletteInput],
        paletteVersion: PosterPaletteVersion = .current
    ) -> [PosterPresentationPaletteResult] {
        resolve(inputs) { input, paletteSeed in
            PosterPalette.mutedPalette(
                title: input.title,
                seed: paletteSeed,
                paletteVersion: paletteVersion
            )
        }
    }

    public static func resolve(
        _ inputs: [PosterPresentationPaletteInput],
        makePalette: (PosterPresentationPaletteInput, Int) -> PosterPalette
    ) -> [PosterPresentationPaletteResult] {
        var output: [PosterPresentationPaletteResult] = []
        output.reserveCapacity(inputs.count)
        for input in inputs {
            var acceptedPalette = makePalette(input, input.seed)
            var acceptedSeed = input.seed
            var rerollCount = 0
            while let previous = output.last?.palette,
                  collides(acceptedPalette, with: previous),
                  rerollCount < maximumRerollCount {
                rerollCount += 1
                acceptedSeed = input.seed &+ rerollCount &* rerollStride
                acceptedPalette = makePalette(input, acceptedSeed)
            }
            output.append(PosterPresentationPaletteResult(
                input: input,
                paletteSeed: acceptedSeed,
                rerollCount: rerollCount,
                palette: acceptedPalette
            ))
        }
        return output
    }

    public static func collides(_ palette: PosterPalette, with previous: PosterPalette) -> Bool {
        guard palette.layer == previous.layer,
              let hue = palette.hueDegrees,
              let previousHue = previous.hueDegrees else {
            return false
        }
        return circularHueDistance(hue, previousHue) < minimumSameLayerHueDistance
    }

    public static func circularHueDistance(_ first: Double, _ second: Double) -> Double {
        let direct = abs(first - second).truncatingRemainder(dividingBy: 360)
        return min(direct, 360 - direct)
    }
}
