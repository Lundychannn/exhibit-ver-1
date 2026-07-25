import ExhibitionPosterLayout
import SwiftUI

public struct ExhibitionPosterCard: View {
    public let title: String
    public let seed: Int
    public let paletteVersion: PosterPaletteVersion

    public init(
        title: String,
        seed: Int,
        paletteVersion: PosterPaletteVersion
    ) {
        self.title = title
        self.seed = seed
        self.paletteVersion = paletteVersion
    }

    public init(record: ExhibitionCoverRecord) {
        self.init(
            title: record.title,
            seed: record.seed,
            paletteVersion: record.paletteVersion
        )
    }

    public var body: some View {
        ExhibitionPosterCover(
            title: title,
            seed: seed,
            paletteVersion: paletteVersion,
            aspectRatio: .landscapeFourToThree
        )
        .aspectRatio(PosterAspectRatio.landscapeFourToThree.value, contentMode: .fit)
        .accessibilityIdentifier("exhibition-poster-card")
    }
}
