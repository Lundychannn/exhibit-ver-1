import ExhibitionPosterLayout
import SwiftUI

let researchCanvas = Color(
    red: 250.0 / 255.0,
    green: 249.0 / 255.0,
    blue: 245.0 / 255.0
)

enum ResearchAssignmentStrategy: String, Sendable {
    case layoutFamily
    case seededCohort

    var label: String {
        switch self {
        case .layoutFamily: "LAYOUT FAMILY · F1 SERIF / F2 SANS"
        case .seededCohort: "SEEDED COHORT · 60% SANS / 40% SERIF"
        }
    }

    func axis(layout: PosterTitleLayout, sourceIndex: Int, wallSeed: Int) -> ResearchVoiceAxis {
        switch self {
        case .layoutFamily:
            return PosterTranslationVoiceAssignment.family(for: layout) == .f1QuietField
                ? .serif : .sans
        case .seededCohort:
            // A wall-level phase rotates a fixed five-card cohort. This produces a stable 3:2
            // ratio without an independent random decision on each card.
            let cycle: [ResearchVoiceAxis] = [.sans, .sans, .serif, .sans, .serif]
            let phase = Int(UInt(bitPattern: wallSeed) % UInt(cycle.count))
            return cycle[(sourceIndex + phase) % cycle.count]
        }
    }
}

struct ResearchWallCard: Sendable {
    let sourceIndex: Int
    let layout: PosterTitleLayout
    let fixture: ResearchCoverFixture
    let axis: ResearchVoiceAxis
    let seed: Int
}

struct TypographyWall: View {
    let mode: ResearchVoiceAxis
    let serifCandidate: ResearchSerifCandidate
    let strategy: ResearchAssignmentStrategy
    let grayscale: Bool
    let count: Int
    let wallSeed: Int
    let wallWidth: CGFloat
    let headerHeight: CGFloat
    let plan: HangingWallPlan<Int>
    let cards: [ResearchWallCard]

    init(
        mode: ResearchVoiceAxis,
        serifCandidate: ResearchSerifCandidate = .instrument,
        strategy: ResearchAssignmentStrategy = .layoutFamily,
        grayscale: Bool,
        count: Int = 30,
        wallSeed: Int = 126_030,
        wallWidth: CGFloat = 348,
        headerHeight: CGFloat = 132
    ) {
        self.mode = mode
        self.serifCandidate = serifCandidate
        self.strategy = strategy
        self.grayscale = grayscale
        self.count = count
        self.wallSeed = wallSeed
        self.wallWidth = wallWidth
        self.headerHeight = headerHeight
        let featured = Set(stride(from: 0, to: count, by: 7))
        let items = (0..<count).map {
            HangingWallItem.generated(id: $0, isFeatured: featured.contains($0))
        }
        let wallPlan = HangingWallEngine().layout(
            items: items,
            wallSeed: wallSeed,
            containerWidth: wallWidth
        )
        self.plan = wallPlan
        self.cards = (0..<count).map { index in
            let layout = PosterTitleLayout.allCases[index % PosterTitleLayout.allCases.count]
            let fixture = compatibleResearchFixture(layout: layout, index: index)
            return ResearchWallCard(
                sourceIndex: index,
                layout: layout,
                fixture: fixture,
                axis: mode == .current
                    ? .current
                    : strategy.axis(layout: layout, sourceIndex: index, wallSeed: wallSeed),
                seed: 120_000 + index
            )
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .frame(width: wallWidth, height: headerHeight, alignment: .topLeading)
            HangingWallSurface(plan: plan) { placement in
                let card = cards[placement.sourceIndex]
                Group {
                    if mode == .current {
                        ExhibitionPosterCover(
                            title: card.fixture.title,
                            secondaryTitle: card.fixture.secondary,
                            language: card.fixture.language,
                            seed: card.seed,
                            paletteVersion: .v2,
                            aspectRatio: PosterAspectRatio(width: 3, height: 4),
                            layoutOverride: card.layout,
                            visibleViewportAspectRatio: placement.width / placement.height
                        )
                    } else {
                        ResearchPosterCover(
                            fixture: card.fixture,
                            seed: card.seed,
                            layout: card.layout,
                            axis: card.axis,
                            serifCandidate: serifCandidate,
                            visibleViewportAspectRatio: placement.width / placement.height
                        )
                    }
                }
                .grayscale(grayscale ? 1 : 0)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 22)
        .padding(.bottom, 24)
        .frame(
            width: wallWidth + 48,
            height: 22 + headerHeight + plan.bounds.height + 24,
            alignment: .topLeading
        )
        .background(researchCanvas)
    }

    private var header: some View {
        let axisHistogram = Dictionary(grouping: cards, by: \.axis).mapValues(\.count)
        return VStack(alignment: .leading, spacing: 5) {
            Text("BATCH 12 · 30 · \(grayscale ? "GRAYSCALE" : "COLOR")")
                .font(.system(size: 13, weight: .bold, design: .rounded))
            Text(headerVoice)
                .font(.system(size: 9.2, weight: .semibold, design: .monospaced))
            Text("ROWS \(plan.rows.count)   FEATURED→LARGE \(plan.featuredInLargeSlotCount)   SEED \(wallSeed)")
                .font(.system(size: 8.2, weight: .medium, design: .monospaced))
            Text(templateHistogramLine(plan.templateHistogram()))
                .font(.system(size: 7.7, weight: .medium, design: .monospaced))
            Text("AXES · CURRENT \(axisHistogram[.current, default: 0]) · SANS \(axisHistogram[.sans, default: 0]) · SERIF \(axisHistogram[.serif, default: 0])")
                .font(.system(size: 7.7, weight: .semibold, design: .monospaced))
            Text(mode == .current ? "FROZEN PRODUCTION COVER" : strategy.label)
                .font(.system(size: 7.4, design: .monospaced))
            Text("CANVAS #FAF9F5 · RESEARCH ONLY · NO PRODUCTION DEFAULTS")
                .font(.system(size: 7.2, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(Color.black.opacity(0.82))
    }

    private var headerVoice: String {
        switch mode {
        case .current: "CURRENT · SINGLE PRODUCTION VOICE"
        case .sans: "SANS-ONLY DIAGNOSTIC"
        case .serif: "DUAL · SERIF LATIN \(serifCandidate.displayName.uppercased())"
        }
    }
}

struct StrategyComparisonBoard: View {
    let grayscale: Bool
    private let specs: [(ResearchSerifCandidate, ResearchAssignmentStrategy)] = [
        (.instrument, .layoutFamily),
        (.instrument, .seededCohort),
        (.fraunces, .layoutFamily),
        (.fraunces, .seededCohort),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            researchBoardHeader(
                "BATCH 12 · ASSIGNMENT STRATEGY · \(grayscale ? "GRAYSCALE" : "COLOR")",
                "FAMILY VS WALL-SEEDED 60:40 COHORT · ONE CARD = ONE AXIS"
            )
            HStack(alignment: .top, spacing: 18) {
                ForEach(Array(specs.enumerated()), id: \.offset) { _, spec in
                    TypographyWall(
                        mode: .serif,
                        serifCandidate: spec.0,
                        strategy: spec.1,
                        grayscale: grayscale,
                        count: 18,
                        wallSeed: 126_018,
                        wallWidth: 224,
                        headerHeight: 128
                    )
                }
            }
        }
        .padding(28)
        .background(researchCanvas)
    }
}

enum ResearchMemberKind: String, Sendable {
    case titleLayout = "TITLE"
    case motif = "MOTIF"
    case pattern = "PATTERN"
}

struct ResearchEngineMember: Identifiable, Sendable {
    let id: String
    let kind: ResearchMemberKind
    let name: String
    let layout: PosterTitleLayout
    let fixture: ResearchCoverFixture
    let seed: Int
    let paletteVersion: PosterPaletteVersion
}

enum ResearchEngineInventory {
    static func members() -> [ResearchEngineMember] {
        var result: [ResearchEngineMember] = []
        for (index, layout) in PosterTitleLayout.allCases.enumerated() {
            result.append(.init(
                id: "layout-\(layout.rawValue)",
                kind: .titleLayout,
                name: layout.rawValue,
                layout: layout,
                fixture: compatibleResearchFixture(layout: layout, index: index),
                seed: 125_000 + index,
                paletteVersion: .v2
            ))
        }
        for (index, motif) in PosterMotif.allCases.enumerated() {
            let fixture = researchFixtures[index % researchFixtures.count]
            result.append(.init(
                id: "motif-\(motif.rawValue)",
                kind: .motif,
                name: motif.rawValue,
                layout: .bilingualCross,
                fixture: fixture,
                seed: v1Seed(title: fixture.title, motif: motif, pattern: nil),
                paletteVersion: .v1
            ))
        }
        for (index, pattern) in PosterPattern.allCases.enumerated() {
            let fixture = researchFixtures[(index + 2) % researchFixtures.count]
            result.append(.init(
                id: "pattern-\(pattern.rawValue)",
                kind: .pattern,
                name: pattern.rawValue,
                layout: .bilingualCross,
                fixture: fixture,
                seed: v1Seed(title: fixture.title, motif: nil, pattern: pattern),
                paletteVersion: .v1
            ))
        }
        return result
    }

    private static func v1Seed(
        title: String,
        motif targetMotif: PosterMotif?,
        pattern targetPattern: PosterPattern?
    ) -> Int {
        for seed in 0..<100_000 {
            let plan = PosterDecorationPlan.generate(title: title, seed: seed, paletteVersion: .v1)
            let motifMatches = targetMotif.map { plan.motif == $0 } ?? (plan.motif != .none)
            let patternMatches = targetPattern.map { plan.pattern == $0 } ?? true
            if motifMatches && patternMatches { return seed }
        }
        preconditionFailure("Unable to expose v1 member")
    }
}

struct FullMemberTypographyBoard: View {
    let members: [ResearchEngineMember]
    private let cardWidth: CGFloat = 170

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            researchBoardHeader(
                "BATCH 12 · FULL ENGINE MEMBER TYPOGRAPHY TABLE",
                "CURRENT / INSTRUMENT PAIR / FRAUNCES PAIR · FIVE-SCRIPT ROTATION"
            )
            HStack(spacing: 16) {
                Text("MEMBER")
                    .frame(width: 190, alignment: .leading)
                Text("CURRENT")
                Text("DUAL · I")
                Text("DUAL · II")
            }
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            ForEach(members) { member in
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(member.kind.rawValue)
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                        Text(member.name)
                            .font(.system(size: 13, weight: .semibold))
                        Text(member.fixture.id.uppercased())
                            .font(.system(size: 8, design: .monospaced))
                        Text(member.paletteVersion == .v1 ? "v1 member exposure" : "v2 live title path")
                            .font(.system(size: 7.5))
                            .foregroundStyle(.secondary)
                    }
                    .frame(width: 190, height: cardWidth / 0.75, alignment: .topLeading)
                    productionCard(member)
                    researchCard(member, candidate: .instrument)
                    researchCard(member, candidate: .fraunces)
                }
            }
        }
        .padding(28)
        .background(researchCanvas)
    }

    private func productionCard(_ member: ResearchEngineMember) -> some View {
        ExhibitionPosterCover(
            title: member.fixture.title,
            secondaryTitle: member.fixture.secondary,
            language: member.fixture.language,
            seed: member.seed,
            paletteVersion: member.paletteVersion,
            aspectRatio: PosterAspectRatio(width: 3, height: 4),
            layoutOverride: member.layout
        )
        .frame(width: cardWidth, height: cardWidth / 0.75)
    }

    private func researchCard(
        _ member: ResearchEngineMember,
        candidate: ResearchSerifCandidate
    ) -> some View {
        let axis = ResearchAssignmentStrategy.layoutFamily.axis(
            layout: member.layout,
            sourceIndex: 0,
            wallSeed: member.seed
        )
        return ResearchPosterCover(
            fixture: member.fixture,
            seed: member.seed,
            layout: member.layout,
            axis: axis,
            serifCandidate: candidate,
            paletteVersion: member.paletteVersion
        )
        .frame(width: cardWidth, height: cardWidth / 0.75)
    }
}

func compatibleResearchFixture(layout: PosterTitleLayout, index: Int) -> ResearchCoverFixture {
    switch layout {
    case .verticalColumns, .edgeBand:
        researchFixtures.first { $0.id == "ja" }!
    case .rightToLeftBlock:
        researchFixtures.first { $0.id == "ar" }!
    default:
        researchFixtures[index % researchFixtures.count]
    }
}

func researchBoardHeader(_ title: String, _ subtitle: String) -> some View {
    VStack(alignment: .leading, spacing: 5) {
        Text(title).font(.system(size: 15, weight: .bold, design: .rounded))
        Text(subtitle).font(.system(size: 9, weight: .medium, design: .monospaced))
        Text("CANVAS #FAF9F5 · RESEARCH ONLY · FROZEN COLOR / HANGING CONSTANTS UNCHANGED")
            .font(.system(size: 8, design: .monospaced))
            .foregroundStyle(.secondary)
    }
    .foregroundStyle(Color.black.opacity(0.84))
}

func templateHistogramLine(_ histogram: [HangingWallTemplateID: Int]) -> String {
    let labels: [(HangingWallTemplateID, String)] = [
        (.single, "S"), (.equalPair, "2="), (.largeSmall, "L/S"),
        (.smallLarge, "S/L"), (.triptych, "3"), (.largeStack, "L/ST"),
        (.stackLarge, "ST/L"), (.tailSingle, "TAIL"),
    ]
    return labels.map { "\($0.1):\(histogram[$0.0, default: 0])" }.joined(separator: "  ")
}
