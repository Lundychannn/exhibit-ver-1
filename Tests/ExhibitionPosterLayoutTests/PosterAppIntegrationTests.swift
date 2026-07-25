import ExhibitionPosterAppIntegration
import ExhibitionPosterLayout
import SwiftData
import XCTest

@MainActor
final class PosterAppIntegrationTests: XCTestCase {
    func testNewDraftDefaultsToLayeredV2AndRerollOnlyIncrementsSeed() {
        var draft = ExhibitionCoverDraft(title: "New layered exhibition", seed: 41)
        XCTAssertEqual(draft.paletteVersion, .v2)
        draft.reroll()
        XCTAssertEqual(draft.seed, 42)
        XCTAssertEqual(draft.paletteVersion, .v2)
    }

    func testDraftRerollAndCommitPreserveTheThreeFieldContract() {
        var draft = ExhibitionCoverDraft(
            title: "  流動的邊界  ",
            seed: 8,
            paletteVersion: .v1
        )
        draft.reroll()
        XCTAssertEqual(draft.seed, 9)

        let record = draft.makeRecord()
        XCTAssertEqual(record.title, "流動的邊界")
        XCTAssertEqual(record.seed, 9)
        XCTAssertEqual(record.paletteVersion, .v1)
    }

    func testSwiftDataSchemaAndRoundTripContainOnlyTitleSeedAndPaletteVersion() throws {
        let schema = Schema([ExhibitionCoverRecord.self])
        let entity = try XCTUnwrap(schema.entities.first)
        XCTAssertEqual(
            Set(entity.properties.map(\.name)),
            Set(["title", "seed", "paletteVersion"])
        )

        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: ExhibitionCoverRecord.self,
            configurations: configuration
        )
        let context = ModelContext(container)
        context.insert(ExhibitionCoverRecord(
            title: "境界 Border 光 Light",
            seed: 14,
            paletteVersion: .v1
        ))
        try context.save()

        let fetched = try XCTUnwrap(context.fetch(FetchDescriptor<ExhibitionCoverRecord>()).first)
        XCTAssertEqual(fetched.title, "境界 Border 光 Light")
        XCTAssertEqual(fetched.seed, 14)
        XCTAssertEqual(fetched.paletteVersion, .v1)
    }

    func testPersistedValuesReconstructTheSameV1Palette() {
        let record = ExhibitionCoverRecord(
            title: "Archives of Memory",
            seed: 31,
            paletteVersion: .v1
        )
        let first = PosterPalette.mutedPalette(
            title: record.title,
            seed: record.seed,
            paletteVersion: record.paletteVersion
        )
        let second = PosterPalette.mutedPalette(
            title: record.title,
            seed: record.seed,
            paletteVersion: record.paletteVersion
        )
        XCTAssertEqual(first, second)
        XCTAssertEqual(first.paletteVersion, .v1)
    }
}
