import Foundation

public enum HangingWallDisplayPolicy {
    public static let minimumAspectRatio = 0.66
    public static let maximumAspectRatio = 0.75
    public static let generatedCoverAspectRatio = 0.75

    public static func clampedAspectRatio(_ value: Double) -> Double {
        guard value.isFinite else { return generatedCoverAspectRatio }
        return min(maximumAspectRatio, max(minimumAspectRatio, value))
    }
}

public struct HangingWallItem<ID: Hashable & Sendable>: Hashable, Sendable {
    public let id: ID
    public let displayAspectRatio: Double
    public let isFeatured: Bool

    public init(id: ID, displayAspectRatio: Double, isFeatured: Bool = false) {
        self.id = id
        self.displayAspectRatio = HangingWallDisplayPolicy.clampedAspectRatio(displayAspectRatio)
        self.isFeatured = isFeatured
    }

    public static func generated(id: ID, isFeatured: Bool = false) -> Self {
        Self(
            id: id,
            displayAspectRatio: HangingWallDisplayPolicy.generatedCoverAspectRatio,
            isFeatured: isFeatured
        )
    }
}

public enum HangingWallTemplateID: String, CaseIterable, Codable, Hashable, Sendable {
    case single
    case equalPair
    case largeSmall
    case smallLarge
    case triptych
    case largeStack
    case stackLarge
    case tailSingle

    /// `tailSingle` is deliberately excluded: it is a remainder fallback, not an eighth member.
    public static let memberCases: [Self] = [
        .single,
        .equalPair,
        .largeSmall,
        .smallLarge,
        .triptych,
        .largeStack,
        .stackLarge,
    ]
}

public struct HangingWallTemplateWeights: Equatable, Sendable {
    public var single: Int
    public var equalPair: Int
    public var largeSmall: Int
    public var smallLarge: Int
    public var triptych: Int
    public var largeStack: Int
    public var stackLarge: Int

    public init(
        single: Int = 1,
        equalPair: Int = 1,
        largeSmall: Int = 1,
        smallLarge: Int = 1,
        triptych: Int = 1,
        largeStack: Int = 1,
        stackLarge: Int = 1
    ) {
        self.single = single
        self.equalPair = equalPair
        self.largeSmall = largeSmall
        self.smallLarge = smallLarge
        self.triptych = triptych
        self.largeStack = largeStack
        self.stackLarge = stackLarge
    }

    public static let equal = HangingWallTemplateWeights()

    public func weight(for template: HangingWallTemplateID) -> Int {
        let raw: Int
        switch template {
        case .single: raw = single
        case .equalPair: raw = equalPair
        case .largeSmall: raw = largeSmall
        case .smallLarge: raw = smallLarge
        case .triptych: raw = triptych
        case .largeStack: raw = largeStack
        case .stackLarge: raw = stackLarge
        case .tailSingle: raw = 1
        }
        // A zero weight never removes a member. Removal is expressed only by the member list.
        return max(1, raw)
    }
}

public struct HangingWallPlacement<ID: Hashable & Sendable>: Hashable, Sendable {
    public let item: HangingWallItem<ID>
    public let sourceIndex: Int
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double
    public let rowIndex: Int
    public let template: HangingWallTemplateID
    public let slotIndex: Int
    public let stackIndex: Int?
    public let isLargeSlot: Bool

    public var maxX: Double { x + width }
    public var maxY: Double { y + height }
    public var centerY: Double { y + height / 2 }
}

public struct HangingWallBlock: Hashable, Sendable {
    public let slotIndex: Int
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double
    public let isStack: Bool

    public var maxX: Double { x + width }
    public var centerY: Double { y + height / 2 }
}

public struct HangingWallFeaturedPull: Hashable, Sendable {
    public let featuredSourceIndex: Int
    public let displacedSourceIndex: Int
    public let lookaheadOffset: Int
}

public struct HangingWallRow: Hashable, Sendable {
    public let index: Int
    public let template: HangingWallTemplateID
    public let y: Double
    public let height: Double
    public let gapAfter: Double
    public let blocks: [HangingWallBlock]
    public let sourceIndicesInVisualOrder: [Int]
    public let featuredPull: HangingWallFeaturedPull?

    public var maxY: Double { y + height }
    public var rightEdge: Double { blocks.map(\.maxX).max() ?? 0 }
}

public struct HangingWallBounds: Hashable, Sendable {
    public let minX: Double
    public let minY: Double
    public let maxX: Double
    public let maxY: Double

    public var width: Double { max(0, maxX - minX) }
    public var height: Double { max(0, maxY - minY) }
}

public struct HangingWallPlan<ID: Hashable & Sendable>: Sendable {
    public let containerWidth: Double
    public let wallSeed: Int
    public let placements: [HangingWallPlacement<ID>]
    public let rows: [HangingWallRow]
    public let bounds: HangingWallBounds

    public var contentHeight: Double { bounds.height }

    public func templateHistogram() -> [HangingWallTemplateID: Int] {
        rows.reduce(into: [:]) { result, row in
            result[row.template, default: 0] += 1
        }
    }

    public var featuredInLargeSlotCount: Int {
        placements.lazy.filter { $0.item.isFeatured && $0.isLargeSlot }.count
    }
}

public struct HangingWallEngine: Sendable {
    public struct DebugOptions: Equatable, Sendable {
        public enum VerticalOffsetMode: Double, Sendable {
            case zeroForDeviceReview = 0
            case approvedFivePoints = 5
        }

        public var verticalOffsetMode: VerticalOffsetMode

        public init(verticalOffsetMode: VerticalOffsetMode = .approvedFivePoints) {
            self.verticalOffsetMode = verticalOffsetMode
        }

        public static let production = DebugOptions()
    }

    public enum Constants {
        public static let gapWidthRatio = 0.029
        public static let rowGapWidthRatio = 0.040
        public static let stackGapWidthRatio = 0.023
        public static let jitter = 0.35
        public static let verticalOffsetPoints = 5.0
        public static let singleCooldownRows = 3
        public static let singleWidthRatio = 0.80
        public static let singleHeightCapRatio = 0.86
        public static let tailWidthRatio = 0.62
        public static let singleSlackBand = 0.30...0.70
        public static let featuredLookaheadExtraItems = 2

        /// No literature supports this value. It is an explicit style decision.
        /// Revisit on device before the eighth-batch behavior is considered visually frozen.
        public static let revisitVerticalOffsetOnDevice = true
    }

    public let templateWeights: HangingWallTemplateWeights
    public let memberTemplates: [HangingWallTemplateID]
    private let verticalOffsetPoints: Double

    public init(
        templateWeights: HangingWallTemplateWeights = .equal,
        memberTemplates: [HangingWallTemplateID] = HangingWallTemplateID.memberCases,
        debugOptions: DebugOptions = .production
    ) {
        self.templateWeights = templateWeights
        // Membership, not a zero weight, is the only supported way to suppress a template.
        self.memberTemplates = HangingWallTemplateID.memberCases.filter(memberTemplates.contains)
#if DEBUG
        self.verticalOffsetPoints = debugOptions.verticalOffsetMode.rawValue
#else
        // Device-review zeroing cannot leak into an optimized production build.
        self.verticalOffsetPoints = Constants.verticalOffsetPoints
#endif
    }

    init(
        templateWeights: HangingWallTemplateWeights,
        memberTemplates: [HangingWallTemplateID],
        verticalOffsetPoints: Double
    ) {
        self.templateWeights = templateWeights
        self.memberTemplates = HangingWallTemplateID.memberCases.filter(memberTemplates.contains)
        self.verticalOffsetPoints = max(0, verticalOffsetPoints)
    }

    public func layout<ID: Hashable & Sendable>(
        items: [HangingWallItem<ID>],
        wallSeed: Int,
        containerWidth: Double
    ) -> HangingWallPlan<ID> {
        precondition(containerWidth.isFinite && containerWidth > 0, "Container width must be positive")
        precondition(Set(items.map(\.id)).count == items.count, "Hanging wall item IDs must be unique")

        guard !items.isEmpty else {
            return HangingWallPlan(
                containerWidth: containerWidth,
                wallSeed: wallSeed,
                placements: [],
                rows: [],
                bounds: HangingWallBounds(minX: 0, minY: 0, maxX: containerWidth, maxY: 0)
            )
        }

        var queue = items.enumerated().map { IndexedItem(sourceIndex: $0.offset, item: $0.element) }
        var rows: [HangingWallRow] = []
        var placements: [HangingWallPlacement<ID>] = []
        var previousTemplate: HangingWallTemplateID?
        var singleCooldown = 0
        var rowOriginY = 0.0

        while !queue.isEmpty {
            let rowIndex = rows.count
            let strictCandidates = candidates(
                remainingCount: queue.count,
                queueHeadIsFeatured: queue[0].item.isFeatured,
                singleCooldown: singleCooldown,
                previousTemplate: previousTemplate,
                enforceNoRepeat: true
            )
            let relaxedCandidates = strictCandidates.isEmpty
                ? candidates(
                    remainingCount: queue.count,
                    queueHeadIsFeatured: queue[0].item.isFeatured,
                    singleCooldown: singleCooldown,
                    previousTemplate: previousTemplate,
                    enforceNoRepeat: false
                )
                : strictCandidates
            let template = relaxedCandidates.isEmpty
                ? HangingWallTemplateID.tailSingle
                : Self.weightedTemplate(
                    candidates: relaxedCandidates,
                    weights: templateWeights,
                    randomValue: randomValue(
                        wallSeed: wallSeed,
                        purposeSalt: "template",
                        rowIndex: rowIndex,
                        itemIndex: 0
                    )
                )

            let consumption = min(Self.specification(for: template).consumption, queue.count)
            let pull = applyFeaturedLookahead(
                template: template,
                consumption: consumption,
                queue: &queue
            )
            var rowItems = Array(queue.prefix(consumption))
            queue.removeFirst(consumption)
            moveFirstFeaturedIntoLargeSlot(template: template, rowItems: &rowItems)

            let geometry = makeGeometry(
                template: template,
                items: rowItems,
                wallSeed: wallSeed,
                containerWidth: containerWidth,
                rowIndex: rowIndex,
                rowOriginY: rowOriginY
            )
            placements.append(contentsOf: geometry.placements)
            rows.append(HangingWallRow(
                index: rowIndex,
                template: template,
                y: rowOriginY,
                height: geometry.rowHeight,
                gapAfter: geometry.rowGap,
                blocks: geometry.blocks,
                sourceIndicesInVisualOrder: geometry.placements.map(\.sourceIndex),
                featuredPull: pull
            ))

            rowOriginY += geometry.rowHeight + geometry.rowGap
            previousTemplate = template
            if template == .single {
                singleCooldown = Constants.singleCooldownRows
            } else if singleCooldown > 0 {
                singleCooldown -= 1
            }
        }

        let minX = min(0, placements.map(\.x).min() ?? 0)
        let minY = min(0, placements.map(\.y).min() ?? 0)
        let maxX = max(containerWidth, placements.map(\.maxX).max() ?? containerWidth)
        let structuralMaxY = rows.last?.maxY ?? 0
        let maxY = max(structuralMaxY, placements.map(\.maxY).max() ?? structuralMaxY)
        return HangingWallPlan(
            containerWidth: containerWidth,
            wallSeed: wallSeed,
            placements: placements,
            rows: rows,
            bounds: HangingWallBounds(minX: minX, minY: minY, maxX: maxX, maxY: maxY)
        )
    }

    private func candidates(
        remainingCount: Int,
        queueHeadIsFeatured: Bool,
        singleCooldown: Int,
        previousTemplate: HangingWallTemplateID?,
        enforceNoRepeat: Bool
    ) -> [HangingWallTemplateID] {
        memberTemplates.filter { template in
            let spec = Self.specification(for: template)
            guard spec.consumption <= remainingCount else { return false }
            if enforceNoRepeat, template == previousTemplate { return false }
            if template == .single {
                return queueHeadIsFeatured && singleCooldown == 0
            }
            return true
        }
    }

    /// Exact bag expansion is intentional: it records the batch-8 weighting semantics.
    static func weightedTemplate(
        candidates: [HangingWallTemplateID],
        weights: HangingWallTemplateWeights,
        randomValue: UInt64
    ) -> HangingWallTemplateID {
        precondition(!candidates.isEmpty)
        let bag = candidates.flatMap { template in
            Array(repeating: template, count: weights.weight(for: template))
        }
        return bag[Int(randomValue % UInt64(bag.count))]
    }

    private func applyFeaturedLookahead<ID: Hashable & Sendable>(
        template: HangingWallTemplateID,
        consumption: Int,
        queue: inout [IndexedItem<ID>]
    ) -> HangingWallFeaturedPull? {
        // [§52 M08/S02] The salon anchor principle is a compliance mapping only:
        // an already-featured item may enter an existing large slot; no second anchor system exists.
        let spec = Self.specification(for: template)
        guard spec.largeItemPosition != nil else { return nil }
        let limit = min(queue.count, consumption + Constants.featuredLookaheadExtraItems)
        guard let featuredOffset = queue[..<limit].firstIndex(where: { $0.item.isFeatured }) else {
            return nil
        }
        guard featuredOffset >= consumption else { return nil }
        let rowLastOffset = consumption - 1
        let featuredSourceIndex = queue[featuredOffset].sourceIndex
        let displacedSourceIndex = queue[rowLastOffset].sourceIndex
        queue.swapAt(featuredOffset, rowLastOffset)
        return HangingWallFeaturedPull(
            featuredSourceIndex: featuredSourceIndex,
            displacedSourceIndex: displacedSourceIndex,
            lookaheadOffset: featuredOffset
        )
    }

    private func moveFirstFeaturedIntoLargeSlot<ID: Hashable & Sendable>(
        template: HangingWallTemplateID,
        rowItems: inout [IndexedItem<ID>]
    ) {
        guard let largePosition = Self.specification(for: template).largeItemPosition,
              largePosition < rowItems.count,
              let featuredPosition = rowItems.firstIndex(where: { $0.item.isFeatured }) else {
            return
        }
        rowItems.swapAt(featuredPosition, largePosition)
    }

    private func makeGeometry<ID: Hashable & Sendable>(
        template: HangingWallTemplateID,
        items: [IndexedItem<ID>],
        wallSeed: Int,
        containerWidth: Double,
        rowIndex: Int,
        rowOriginY: Double
    ) -> RowGeometry<ID> {
        if template == .single || template == .tailSingle {
            return makeSingleGeometry(
                template: template,
                item: items[0],
                wallSeed: wallSeed,
                containerWidth: containerWidth,
                rowIndex: rowIndex,
                rowOriginY: rowOriginY
            )
        }

        let spec = Self.specification(for: template)
        let seams = max(0, spec.blocks.count - 1)
        let gaps = (0..<seams).map { seamIndex in
            jittered(
                base: containerWidth * Constants.gapWidthRatio,
                unit: randomUnit(
                    wallSeed: wallSeed,
                    purposeSalt: "row-gap-x",
                    rowIndex: rowIndex,
                    itemIndex: seamIndex
                )
            )
        }
        let availableWidth = containerWidth - gaps.reduce(0, +)
        let relativeWidthTotal = spec.blocks.map(\.relativeWidth).reduce(0, +)
        let blockWidths = spec.blocks.map { availableWidth * $0.relativeWidth / relativeWidthTotal }
        var blockHeights: [Double] = []
        var stackGaps: [Int: Double] = [:]
        for (blockIndex, block) in spec.blocks.enumerated() {
            let width = blockWidths[blockIndex]
            switch block.kind {
            case let .card(itemPosition, _):
                blockHeights.append(width / items[itemPosition].item.displayAspectRatio)
            case let .stack(firstPosition, secondPosition):
                let innerGap = jittered(
                    base: containerWidth * Constants.stackGapWidthRatio,
                    unit: randomUnit(
                        wallSeed: wallSeed,
                        purposeSalt: "stack-gap-y",
                        rowIndex: rowIndex,
                        itemIndex: blockIndex
                    )
                )
                stackGaps[blockIndex] = innerGap
                blockHeights.append(
                    width / items[firstPosition].item.displayAspectRatio
                        + innerGap
                        + width / items[secondPosition].item.displayAspectRatio
                )
            }
        }
        let rowHeight = blockHeights.max() ?? 0
        var x = 0.0
        var blocks: [HangingWallBlock] = []
        var placements: [HangingWallPlacement<ID>] = []
        for (blockIndex, block) in spec.blocks.enumerated() {
            let width = blockWidths[blockIndex]
            let blockHeight = blockHeights[blockIndex]
            // [§52 M03] Museum centerline tradition is translated to a row-local block axis.
            let blockY = rowOriginY + (rowHeight - blockHeight) / 2
            blocks.append(HangingWallBlock(
                slotIndex: blockIndex,
                x: x,
                y: blockY,
                width: width,
                height: blockHeight,
                isStack: block.kind.isStack
            ))
            switch block.kind {
            case let .card(itemPosition, isLarge):
                let indexedItem = items[itemPosition]
                let height = width / indexedItem.item.displayAspectRatio
                placements.append(makePlacement(
                    indexedItem: indexedItem,
                    x: x,
                    baseY: blockY,
                    width: width,
                    height: height,
                    rowIndex: rowIndex,
                    template: template,
                    slotIndex: blockIndex,
                    stackIndex: nil,
                    isLarge: isLarge,
                    wallSeed: wallSeed,
                    visualItemIndex: itemPosition
                ))
            case let .stack(firstPosition, secondPosition):
                let innerGap = stackGaps[blockIndex]!
                let first = items[firstPosition]
                let second = items[secondPosition]
                let firstHeight = width / first.item.displayAspectRatio
                let secondHeight = width / second.item.displayAspectRatio
                placements.append(makePlacement(
                    indexedItem: first,
                    x: x,
                    baseY: blockY,
                    width: width,
                    height: firstHeight,
                    rowIndex: rowIndex,
                    template: template,
                    slotIndex: blockIndex,
                    stackIndex: 0,
                    isLarge: false,
                    wallSeed: wallSeed,
                    visualItemIndex: firstPosition
                ))
                placements.append(makePlacement(
                    indexedItem: second,
                    x: x,
                    baseY: blockY + firstHeight + innerGap,
                    width: width,
                    height: secondHeight,
                    rowIndex: rowIndex,
                    template: template,
                    slotIndex: blockIndex,
                    stackIndex: 1,
                    isLarge: false,
                    wallSeed: wallSeed,
                    visualItemIndex: secondPosition
                ))
            }
            if blockIndex < gaps.count {
                x += width + gaps[blockIndex]
            } else {
                x += width
            }
        }
        let rowGap = jittered(
            base: containerWidth * Constants.rowGapWidthRatio,
            unit: randomUnit(
                wallSeed: wallSeed,
                purposeSalt: "row-gap-y",
                rowIndex: rowIndex,
                itemIndex: 0
            )
        )
        return RowGeometry(
            placements: placements,
            blocks: blocks,
            rowHeight: rowHeight,
            rowGap: rowGap
        )
    }

    private func makeSingleGeometry<ID: Hashable & Sendable>(
        template: HangingWallTemplateID,
        item: IndexedItem<ID>,
        wallSeed: Int,
        containerWidth: Double,
        rowIndex: Int,
        rowOriginY: Double
    ) -> RowGeometry<ID> {
        let width: Double
        let height: Double
        let x: Double
        if template == .single {
            width = containerWidth * Constants.singleWidthRatio
            height = min(
                width / item.item.displayAspectRatio,
                containerWidth * Constants.singleHeightCapRatio
            )
            let slack = containerWidth - width
            let band = Constants.singleSlackBand
            let fraction = band.lowerBound + (band.upperBound - band.lowerBound) * randomUnit(
                wallSeed: wallSeed,
                purposeSalt: "single-x",
                rowIndex: rowIndex,
                itemIndex: 0
            )
            x = slack * fraction
        } else {
            width = containerWidth * Constants.tailWidthRatio
            height = width / item.item.displayAspectRatio
            let rightAligned = randomValue(
                wallSeed: wallSeed,
                purposeSalt: "tail-side",
                rowIndex: rowIndex,
                itemIndex: 0
            ).isMultiple(of: 2)
            x = rightAligned ? containerWidth - width : 0
        }
        let placement = makePlacement(
            indexedItem: item,
            x: x,
            baseY: rowOriginY,
            width: width,
            height: height,
            rowIndex: rowIndex,
            template: template,
            slotIndex: 0,
            stackIndex: nil,
            isLarge: template == .single,
            wallSeed: wallSeed,
            visualItemIndex: 0
        )
        let rowGap = jittered(
            base: containerWidth * Constants.rowGapWidthRatio,
            unit: randomUnit(
                wallSeed: wallSeed,
                purposeSalt: "row-gap-y",
                rowIndex: rowIndex,
                itemIndex: 0
            )
        )
        return RowGeometry(
            placements: [placement],
            blocks: [HangingWallBlock(
                slotIndex: 0,
                x: x,
                y: rowOriginY,
                width: width,
                height: height,
                isStack: false
            )],
            rowHeight: height,
            rowGap: rowGap
        )
    }

    private func makePlacement<ID: Hashable & Sendable>(
        indexedItem: IndexedItem<ID>,
        x: Double,
        baseY: Double,
        width: Double,
        height: Double,
        rowIndex: Int,
        template: HangingWallTemplateID,
        slotIndex: Int,
        stackIndex: Int?,
        isLarge: Bool,
        wallSeed: Int,
        visualItemIndex: Int
    ) -> HangingWallPlacement<ID> {
        // [§52 X01] ±5 pt has no research basis. It is the explicit human style ruling,
        // marked revisit-on-device in Constants rather than mislabelled as installation tolerance.
        let offset = verticalOffsetPoints == 0
            ? 0
            : -verticalOffsetPoints + randomUnit(
                wallSeed: wallSeed,
                purposeSalt: "card-offset-y",
                rowIndex: rowIndex,
                itemIndex: visualItemIndex
            ) * verticalOffsetPoints * 2
        return HangingWallPlacement(
            item: indexedItem.item,
            sourceIndex: indexedItem.sourceIndex,
            x: x,
            y: baseY + offset,
            width: width,
            height: height,
            rowIndex: rowIndex,
            template: template,
            slotIndex: slotIndex,
            stackIndex: stackIndex,
            isLargeSlot: isLarge
        )
    }

    /// [§52 M04/S04] The selected J=0.35 means ±17.5%, never ±35%.
    func jittered(base: Double, unit: Double) -> Double {
        base * (1 - Constants.jitter / 2 + unit * Constants.jitter)
    }

    func randomUnit(
        wallSeed: Int,
        purposeSalt: String,
        rowIndex: Int,
        itemIndex: Int
    ) -> Double {
        let mixed = randomValue(
            wallSeed: wallSeed,
            purposeSalt: purposeSalt,
            rowIndex: rowIndex,
            itemIndex: itemIndex
        )
        return Double(mixed >>> 11) / 9_007_199_254_740_992.0
    }

    func randomValue(
        wallSeed: Int,
        purposeSalt: String,
        rowIndex: Int,
        itemIndex: Int
    ) -> UInt64 {
        let seedBits = UInt64(truncatingIfNeeded: wallSeed)
        let rowBits = UInt64(truncatingIfNeeded: rowIndex)
        let itemBits = UInt64(truncatingIfNeeded: itemIndex)
        let combined = seedBits
            ^ Self.stableHash(purposeSalt)
            ^ (rowBits &* 0xD1B5_4A32_D192_ED03)
            ^ (itemBits &* 0x94D0_49BB_1331_11EB)
        return Self.splitMix64(combined)
    }

    static func splitMix64(_ value: UInt64) -> UInt64 {
        var result = value &+ 0x9E37_79B9_7F4A_7C15
        result = (result ^ (result >>> 30)) &* 0xBF58_476D_1CE4_E5B9
        result = (result ^ (result >>> 27)) &* 0x94D0_49BB_1331_11EB
        return result ^ (result >>> 31)
    }

    private static func stableHash(_ value: String) -> UInt64 {
        value.utf8.reduce(0xcbf29ce484222325) { partial, byte in
            (partial ^ UInt64(byte)) &* 0x100000001b3
        }
    }

    private static func specification(for template: HangingWallTemplateID) -> TemplateSpecification {
        switch template {
        case .single:
            TemplateSpecification(
                consumption: 1,
                blocks: [.init(relativeWidth: 1, kind: .card(itemPosition: 0, isLarge: true))],
                largeItemPosition: 0
            )
        case .equalPair:
            TemplateSpecification(
                consumption: 2,
                blocks: [
                    .init(relativeWidth: 1, kind: .card(itemPosition: 0, isLarge: false)),
                    .init(relativeWidth: 1, kind: .card(itemPosition: 1, isLarge: false)),
                ],
                largeItemPosition: nil
            )
        case .largeSmall:
            TemplateSpecification(
                consumption: 2,
                blocks: [
                    .init(relativeWidth: 1.6, kind: .card(itemPosition: 0, isLarge: true)),
                    .init(relativeWidth: 1, kind: .card(itemPosition: 1, isLarge: false)),
                ],
                largeItemPosition: 0
            )
        case .smallLarge:
            TemplateSpecification(
                consumption: 2,
                blocks: [
                    .init(relativeWidth: 1, kind: .card(itemPosition: 0, isLarge: false)),
                    .init(relativeWidth: 1.6, kind: .card(itemPosition: 1, isLarge: true)),
                ],
                largeItemPosition: 1
            )
        case .triptych:
            TemplateSpecification(
                consumption: 3,
                blocks: [
                    .init(relativeWidth: 1, kind: .card(itemPosition: 0, isLarge: false)),
                    .init(relativeWidth: 1, kind: .card(itemPosition: 1, isLarge: false)),
                    .init(relativeWidth: 1, kind: .card(itemPosition: 2, isLarge: false)),
                ],
                largeItemPosition: nil
            )
        case .largeStack:
            TemplateSpecification(
                consumption: 3,
                blocks: [
                    .init(relativeWidth: 1.5, kind: .card(itemPosition: 0, isLarge: true)),
                    .init(relativeWidth: 1, kind: .stack(firstPosition: 1, secondPosition: 2)),
                ],
                largeItemPosition: 0
            )
        case .stackLarge:
            TemplateSpecification(
                consumption: 3,
                blocks: [
                    .init(relativeWidth: 1, kind: .stack(firstPosition: 0, secondPosition: 1)),
                    .init(relativeWidth: 1.5, kind: .card(itemPosition: 2, isLarge: true)),
                ],
                largeItemPosition: 2
            )
        case .tailSingle:
            TemplateSpecification(
                consumption: 1,
                blocks: [.init(relativeWidth: 1, kind: .card(itemPosition: 0, isLarge: false))],
                largeItemPosition: nil
            )
        }
    }
}

private struct IndexedItem<ID: Hashable & Sendable>: Sendable {
    let sourceIndex: Int
    let item: HangingWallItem<ID>
}

private struct RowGeometry<ID: Hashable & Sendable> {
    let placements: [HangingWallPlacement<ID>]
    let blocks: [HangingWallBlock]
    let rowHeight: Double
    let rowGap: Double
}

private struct TemplateSpecification {
    let consumption: Int
    let blocks: [BlockSpecification]
    let largeItemPosition: Int?
}

private struct BlockSpecification {
    let relativeWidth: Double
    let kind: BlockKind
}

private enum BlockKind {
    case card(itemPosition: Int, isLarge: Bool)
    case stack(firstPosition: Int, secondPosition: Int)

    var isStack: Bool {
        if case .stack = self { return true }
        return false
    }
}
