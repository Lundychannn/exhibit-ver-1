import SwiftData
import SwiftUI
import XCTest
@testable import ExhibitionApp

@MainActor
final class ExhibitionAppSmokeTests: XCTestCase {
    func testRootModelContainerStartsWithV1Schema() throws {
        let container = try AppModelContainer.make(inMemory: true)

        XCTAssertEqual(container.schema.entities.count, 6)
        XCTAssertNotNil(container.mainContext.container)
    }

    func testExhibitionPosterCoverRendersFromTheAppModule() {
        let renderer = ImageRenderer(content: PosterEngineSmokeView())
        renderer.scale = 1

        XCTAssertNotNil(renderer.uiImage)
    }

    func testHangingWallSurfaceRendersFromTheAppModule() {
        let renderer = ImageRenderer(content: HangingWallEngineSmokeView())
        renderer.scale = 1

        XCTAssertNotNil(renderer.uiImage)
    }
}
