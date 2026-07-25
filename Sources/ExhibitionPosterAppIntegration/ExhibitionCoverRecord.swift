import ExhibitionPosterLayout
import Foundation
import SwiftData

/// The persisted cover contract intentionally contains no image or derived color/layout fields.
@Model
public final class ExhibitionCoverRecord {
    public var title: String
    public var seed: Int
    public var paletteVersion: PosterPaletteVersion

    public init(
        title: String,
        seed: Int = 0,
        paletteVersion: PosterPaletteVersion = .current
    ) {
        self.title = title
        self.seed = seed
        self.paletteVersion = paletteVersion
    }
}

public struct ExhibitionCoverDraft: Equatable, Sendable {
    public var title: String
    public var seed: Int
    public let paletteVersion: PosterPaletteVersion

    public init(
        title: String = "",
        seed: Int = 0,
        paletteVersion: PosterPaletteVersion = .current
    ) {
        self.title = title
        self.seed = seed
        self.paletteVersion = paletteVersion
    }

    public mutating func reroll() {
        seed = seed == .max ? 0 : seed + 1
    }

    @MainActor
    public func makeRecord() -> ExhibitionCoverRecord {
        ExhibitionCoverRecord(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            seed: seed,
            paletteVersion: paletteVersion
        )
    }
}
