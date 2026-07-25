import SwiftData
import SwiftUI
import XCTest
@testable import ExhibitionApp

@MainActor
final class AppShellNavigationTests: XCTestCase {
    func testTabSwitchingPreservesIndependentNavigationPaths() {
        var state = AppShellNavigationState()
        state.historyPath.append("history-detail")

        state.requestSelection(.profile)
        state.profilePath.append("profile-detail")
        state.requestSelection(.history)

        XCTAssertEqual(state.selectedTab, .history)
        XCTAssertEqual(state.historyPath.count, 1)
        XCTAssertEqual(state.profilePath.count, 1)
    }

    func testRecordTabPresentsSheetWithoutChangingCurrentTab() {
        var state = AppShellNavigationState()
        state.requestSelection(.profile)

        state.requestSelection(.record)

        XCTAssertEqual(state.selectedTab, .profile)
        XCTAssertEqual(state.presentedSheet, .manualEntry)

        state.presentedSheet = nil
        XCTAssertEqual(state.selectedTab, .profile)
    }

    func testManualSheetSaveIsImmediatelyVisibleToHistoryFetch() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let visitDate = Date(timeIntervalSince1970: 1_730_000_000)
        let service = ExhibitionCreationService(
            context: context,
            seedGenerator: { 303 }
        )
        let input = ExhibitionCreationInput(
            title: "Immediate History",
            visitDate: visitDate,
            status: .visited,
            venueName: "History Venue"
        )

        try service.save(input, ingestionState: .complete)
        let records = try context.fetch(
            FetchDescriptor<ExhibitionRecord>(
                sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
            )
        )

        XCTAssertEqual(records.first?.title, "Immediate History")
        XCTAssertEqual(records.first?.venue?.canonicalName, "History Venue")
        XCTAssertEqual(records.first?.visitDate, visitDate)
    }
}
