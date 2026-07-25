import XCTest
@testable import ExhibitionPosterLayout

final class HangingWallEngineTests: XCTestCase {
    private let width = 348.0

    func testDisplayRatioClampsWithoutMutatingSourceSemantics() {
        XCTAssertEqual(HangingWallDisplayPolicy.clampedAspectRatio(0.50), 0.66)
        XCTAssertEqual(HangingWallDisplayPolicy.clampedAspectRatio(0.70), 0.70)
        XCTAssertEqual(HangingWallDisplayPolicy.clampedAspectRatio(0.90), 0.75)
        XCTAssertEqual(HangingWallDisplayPolicy.clampedAspectRatio(.infinity), 0.75)
        XCTAssertEqual(HangingWallItem.generated(id: 1).displayAspectRatio, 0.75)
    }

    func testJitterIsSymmetricPlusOrMinusSeventeenPointFivePercent() {
        let engine = HangingWallEngine()
        XCTAssertEqual(engine.jittered(base: 100, unit: 0), 82.5, accuracy: 1e-12)
        XCTAssertEqual(engine.jittered(base: 100, unit: 0.5), 100, accuracy: 1e-12)
        XCTAssertEqual(engine.jittered(base: 100, unit: 1), 117.5, accuracy: 1e-12)
    }

    func testExactConsumptionForEveryCountFromOneThroughFifty() {
        let engine = HangingWallEngine()
        for count in 1...50 {
            let plan = engine.layout(
                items: items(count: count),
                wallSeed: count * 97,
                containerWidth: width
            )
            XCTAssertEqual(plan.placements.count, count, "count=\(count)")
            XCTAssertEqual(Set(plan.placements.map(\.sourceIndex)), Set(0..<count), "count=\(count)")
            XCTAssertEqual(plan.rows.flatMap(\.sourceIndicesInVisualOrder).count, count)
        }
    }

    func testMemberTemplatesDoNotRepeatOnAdjacentRows() {
        let engine = HangingWallEngine()
        for count in 2...50 {
            for seed in [0, 1, 17, 65_537] {
                let rows = engine.layout(
                    items: items(count: count, featured: Set(stride(from: 0, to: count, by: 7))),
                    wallSeed: seed,
                    containerWidth: width
                ).rows
                for pair in zip(rows, rows.dropFirst()) {
                    XCTAssertNotEqual(pair.0.template, pair.1.template, "count=\(count), seed=\(seed)")
                }
            }
        }
    }

    func testSingleIsFeaturedOnlyAndLeavesThreeCompleteRowsOfCooldown() {
        let engine = HangingWallEngine(
            templateWeights: .equal,
            memberTemplates: [.single, .equalPair],
            verticalOffsetPoints: 0
        )
        let plan = engine.layout(
            items: items(count: 30, featured: Set(0..<30)),
            wallSeed: 431,
            containerWidth: width
        )
        let singleRows = plan.rows.filter { $0.template == .single }.map(\.index)
        XCTAssertFalse(singleRows.isEmpty)
        for pair in zip(singleRows, singleRows.dropFirst()) {
            XCTAssertGreaterThanOrEqual(pair.1 - pair.0, 4)
        }
        for placement in plan.placements where placement.template == .single {
            XCTAssertTrue(placement.item.isFeatured)
        }
    }

    func testRegularRowsCloseAndEveryHorizontalGapStaysInsideTheJitterBand() {
        let engine = HangingWallEngine()
        let plan = engine.layout(
            items: items(count: 50, featured: [0, 8, 17, 31, 46]),
            wallSeed: 9_876,
            containerWidth: width
        )
        let baseGap = width * HangingWallEngine.Constants.gapWidthRatio
        let lower = baseGap * 0.825
        let upper = baseGap * 1.175
        for row in plan.rows where ![.single, .tailSingle].contains(row.template) {
            XCTAssertEqual(row.rightEdge, width, accuracy: 1)
            for pair in zip(row.blocks, row.blocks.dropFirst()) {
                let gap = pair.1.x - pair.0.maxX
                XCTAssertGreaterThanOrEqual(gap, lower - 1e-9)
                XCTAssertLessThan(gap, upper + 1e-9)
            }
        }
    }

    func testZeroOffsetStateAlignsEveryBlockCenterlineIncludingStackBlocks() {
        let consumptions: [(HangingWallTemplateID, Int)] = [
            (.single, 1), (.equalPair, 2), (.largeSmall, 2), (.smallLarge, 2),
            (.triptych, 3), (.largeStack, 3), (.stackLarge, 3),
        ]
        for (template, count) in consumptions {
            let engine = HangingWallEngine(
                templateWeights: .equal,
                memberTemplates: [template],
                verticalOffsetPoints: 0
            )
            let featured: Set<Int> = template == .single ? [0] : []
            let plan = engine.layout(
                items: items(count: count, featured: featured),
                wallSeed: 42,
                containerWidth: width
            )
            let row = try! XCTUnwrap(plan.rows.first)
            let axis = row.y + row.height / 2
            for block in row.blocks {
                XCTAssertEqual(block.centerY, axis, accuracy: 1e-9, "template=\(template)")
                let cards = plan.placements.filter { $0.rowIndex == row.index && $0.slotIndex == block.slotIndex }
                if block.isStack {
                    XCTAssertEqual(cards.count, 2)
                    XCTAssertEqual(cards[0].y, block.y, accuracy: 1e-9)
                    XCTAssertEqual(cards[1].maxY, block.y + block.height, accuracy: 1e-9)
                    let stackGap = cards[1].y - cards[0].maxY
                    let base = width * HangingWallEngine.Constants.stackGapWidthRatio
                    XCTAssertGreaterThanOrEqual(stackGap, base * 0.825 - 1e-9)
                    XCTAssertLessThan(stackGap, base * 1.175 + 1e-9)
                } else {
                    XCTAssertEqual(cards.count, 1)
                    XCTAssertEqual(cards[0].centerY, axis, accuracy: 1e-9)
                }
            }
        }
    }

    func testProductionCardOffsetsStayWithinFivePointsOfZeroOffsetGeometry() {
        let production = HangingWallEngine()
        let zero = HangingWallEngine(
            templateWeights: .equal,
            memberTemplates: HangingWallTemplateID.memberCases,
            verticalOffsetPoints: 0
        )
        let source = items(count: 50, featured: [0, 9, 20, 36])
        let actual = production.layout(items: source, wallSeed: 808, containerWidth: width)
        let baseline = zero.layout(items: source, wallSeed: 808, containerWidth: width)
        XCTAssertEqual(actual.placements.map(\.sourceIndex), baseline.placements.map(\.sourceIndex))
        for (actualCard, baseCard) in zip(actual.placements, baseline.placements) {
            XCTAssertLessThanOrEqual(abs(actualCard.y - baseCard.y), 5 + 1e-12)
        }
        XCTAssertTrue(HangingWallEngine.Constants.revisitVerticalOffsetOnDevice)
    }

    func testDebugDeviceReviewSwitchChangesOnlyCardYOffset() {
        let source = items(count: 30, featured: [0, 9, 20])
        let five = HangingWallEngine(
            debugOptions: .init(verticalOffsetMode: .approvedFivePoints)
        ).layout(items: source, wallSeed: 808, containerWidth: width)
        let zero = HangingWallEngine(
            debugOptions: .init(verticalOffsetMode: .zeroForDeviceReview)
        ).layout(items: source, wallSeed: 808, containerWidth: width)
        XCTAssertEqual(five.rows, zero.rows)
        XCTAssertEqual(five.placements.map(\.sourceIndex), zero.placements.map(\.sourceIndex))
        XCTAssertEqual(five.placements.map(\.x), zero.placements.map(\.x))
        XCTAssertEqual(five.placements.map(\.width), zero.placements.map(\.width))
        XCTAssertEqual(five.placements.map(\.height), zero.placements.map(\.height))
        XCTAssertNotEqual(five.placements.map(\.y), zero.placements.map(\.y))
    }

    func testChronologyIsStrictWithoutFeaturedPullAndPullIsFullyAudited() {
        let engine = HangingWallEngine(
            templateWeights: .equal,
            memberTemplates: [.largeSmall],
            verticalOffsetPoints: 0
        )
        let ordinary = engine.layout(items: items(count: 8), wallSeed: 1, containerWidth: width)
        XCTAssertEqual(ordinary.rows.flatMap(\.sourceIndicesInVisualOrder), Array(0..<8))

        let source = items(count: 4, featured: [2])
        let pulled = engine.layout(items: source, wallSeed: 1, containerWidth: width)
        let first = try! XCTUnwrap(pulled.rows.first)
        XCTAssertEqual(first.sourceIndicesInVisualOrder, [2, 0])
        XCTAssertEqual(first.featuredPull?.featuredSourceIndex, 2)
        XCTAssertEqual(first.featuredPull?.displacedSourceIndex, 1)
        XCTAssertEqual(first.featuredPull?.lookaheadOffset, 2)
        XCTAssertTrue(pulled.placements.first { $0.sourceIndex == 2 }?.isLargeSlot == true)
        XCTAssertEqual(pulled.rows.dropFirst().flatMap(\.sourceIndicesInVisualOrder), [1, 3])
    }

    func testLayoutIsDeterministicAcrossLargeAndSignedSeedBoundaries() {
        let source = items(count: 50, featured: [0, 12, 29, 48])
        let engine = HangingWallEngine()
        let seeds = [0, Int(Int32.max) + 1, Int(UInt32.max), Int.max - 7_919, -1]
        for seed in seeds {
            let first = engine.layout(items: source, wallSeed: seed, containerWidth: width)
            let second = engine.layout(items: source, wallSeed: seed, containerWidth: width)
            XCTAssertEqual(first.placements, second.placements, "seed=\(seed)")
            XCTAssertEqual(first.rows, second.rows, "seed=\(seed)")
            XCTAssertEqual(first.bounds, second.bounds, "seed=\(seed)")
        }
    }

    func testWeightedBagConvergesAndZeroWeightsAreLiftedToOne() {
        let weighted = HangingWallTemplateWeights(equalPair: 1, largeSmall: 4)
        let engine = HangingWallEngine()
        var largeCount = 0
        let trials = 20_000
        for index in 0..<trials {
            let value = engine.randomValue(
                wallSeed: 55,
                purposeSalt: "weight-property",
                rowIndex: index,
                itemIndex: 0
            )
            if HangingWallEngine.weightedTemplate(
                candidates: [.equalPair, .largeSmall],
                weights: weighted,
                randomValue: value
            ) == .largeSmall {
                largeCount += 1
            }
        }
        XCTAssertEqual(Double(largeCount) / Double(trials), 0.80, accuracy: 0.02)

        let zero = HangingWallTemplateWeights(equalPair: 0, largeSmall: 0)
        XCTAssertEqual(zero.weight(for: .equalPair), 1)
        XCTAssertEqual(zero.weight(for: .largeSmall), 1)

        let membershipControlled = HangingWallEngine(
            templateWeights: HangingWallTemplateWeights(equalPair: 0),
            memberTemplates: [.equalPair, .tailSingle, .equalPair]
        )
        XCTAssertEqual(membershipControlled.memberTemplates, [.equalPair])
        XCTAssertEqual(
            membershipControlled.layout(
                items: items(count: 2),
                wallSeed: 4,
                containerWidth: width
            ).rows.map(\.template),
            [.equalPair]
        )
    }

    func testOneOrdinaryItemUsesTailFallbackAndOneFeaturedItemUsesSingle() {
        for seed in 0..<20 {
            let tail = HangingWallEngine().layout(
                items: items(count: 1),
                wallSeed: seed,
                containerWidth: width
            )
            let tailCard = try! XCTUnwrap(tail.placements.first)
            XCTAssertEqual(tail.rows.first?.template, .tailSingle)
            XCTAssertEqual(tailCard.width, width * 0.62, accuracy: 1e-9)
            XCTAssertTrue(abs(tailCard.x) < 1e-9 || abs(tailCard.maxX - width) < 1e-9)

            let featured = HangingWallEngine().layout(
                items: items(count: 1, featured: [0]),
                wallSeed: seed,
                containerWidth: width
            )
            let featuredCard = try! XCTUnwrap(featured.placements.first)
            XCTAssertEqual(featured.rows.first?.template, .single)
            XCTAssertTrue(featuredCard.item.isFeatured)
            XCTAssertEqual(featuredCard.width, width * 0.80, accuracy: 1e-9)
            XCTAssertLessThanOrEqual(featuredCard.height, width * 0.86 + 1e-9)
        }
    }

    private func items(
        count: Int,
        featured: Set<Int> = []
    ) -> [HangingWallItem<Int>] {
        (0..<count).map { index in
            HangingWallItem(
                id: index,
                displayAspectRatio: [0.66, 0.70, 0.75][index % 3],
                isFeatured: featured.contains(index)
            )
        }
    }
}
