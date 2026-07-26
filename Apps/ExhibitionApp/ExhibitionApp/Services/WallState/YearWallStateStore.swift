import Foundation
import SwiftData

@MainActor
struct YearWallStateStore {
    let context: ModelContext
    var seedGenerator: () -> Int = {
        Int.random(in: 0...Int.max)
    }

    func state(
        for year: Int,
        roomOrdinal: Int = 0
    ) throws -> YearWallState {
        let descriptor = FetchDescriptor<YearWallState>(
            predicate: #Predicate {
                $0.year == year && $0.roomOrdinal == roomOrdinal
            }
        )
        if let existing = try context.fetch(descriptor).first {
            return existing
        }

        let state = YearWallState(
            year: year,
            roomOrdinal: roomOrdinal,
            wallSeed: seedGenerator()
        )
        context.insert(state)
        try context.save()
        return state
    }

    @discardableResult
    func reroll(_ state: YearWallState) throws -> Int {
        let candidate = seedGenerator()
        let nextSeed: Int
        if candidate != state.wallSeed {
            nextSeed = candidate
        } else if state.wallSeed == Int.max {
            nextSeed = 0
        } else {
            nextSeed = state.wallSeed + 1
        }

        state.wallSeed = nextSeed
        try context.save()
        return nextSeed
    }
}
