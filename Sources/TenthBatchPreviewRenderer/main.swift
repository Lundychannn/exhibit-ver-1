import AppKit
import ExhibitionPosterLayout
import SwiftUI

private let wallCanvas = Color(
    red: 250.0 / 255.0,
    green: 249.0 / 255.0,
    blue: 245.0 / 255.0
)

private struct RegressionFixture: Identifiable, Sendable {
    let id: String
    let title: String
    let secondary: String
    let language: PosterLanguage
}

private let regressionFixtures: [RegressionFixture] = [
    .init(id: "ar", title: "ذاكرة المكان", secondary: "MEMORY OF PLACE", language: .arabic),
    .init(id: "th", title: "เวลาและร่องรอย", secondary: "TIME AND TRACE", language: .thai),
    .init(id: "zh", title: "明日檔案", secondary: "ARCHIVE OF TOMORROW", language: .chineseEnglish),
    .init(id: "ja", title: "光の余白", secondary: "THE SPACE OF LIGHT", language: .japaneseEnglish),
    .init(id: "ko", title: "경계의 리듬", secondary: "RHYTHM OF BORDERS", language: .korean),
]

private extension PosterTranslationVoiceFamily {
    var displayLabel: String {
        switch self {
        case .f1QuietField: "F1 · QUIET FIELD"
        case .f2AxialSignal: "F2 · AXIAL SIGNAL"
        case .f3BalancedGeometry: "F3 · BALANCED GEOMETRY"
        }
    }

    var recipeLabel: String {
        switch recipe {
        case .spacedSemibold: "A"
        case .compactMedium: "B"
        case .quietRegular: "C"
        }
    }
}

private enum ComparedMemberKind: String, Sendable {
    case titleLayout = "TITLE LAYOUT"
    case motif = "MOTIF"
    case pattern = "PATTERN"
}

private struct ComparedMember: Identifiable, Sendable {
    let id: String
    let kind: ComparedMemberKind
    let name: String
    let family: PosterTranslationVoiceFamily
    let fixture: RegressionFixture
    let titleLayout: PosterTitleLayout
    let motif: PosterMotif?
    let pattern: PosterPattern?
    let seed: Int
    let paletteVersion: PosterPaletteVersion
    let quantitativeNote: String
}

private enum ProposalCatalog {
    static let members: [ComparedMember] = makeMembers()

    static func validateMembers() {
        precondition(PosterCoverResponsivePolicy.metadataRemovalWidth == 168)
        precondition(PosterCoverResponsivePolicy.secondaryRemovalWidth == 112)
        precondition(PosterBilingualLayoutPlanner.clearanceXHeightMultiplier == 0.75)
        precondition(PosterTitleLayout.allCases.count == 8)
        precondition(PosterMotif.allCases.count == 8)
        precondition(PosterPattern.allCases.count == 4)
        precondition(members.count == 20)
        for member in members {
            switch member.kind {
            case .titleLayout:
                let plan = PosterLayoutEngine().plan(
                    title: member.fixture.title,
                    secondaryTitle: member.titleLayout == .bilingualCross
                        ? member.fixture.secondary
                        : nil,
                    language: member.fixture.language,
                    seed: member.seed,
                    paletteVersion: member.paletteVersion,
                    layoutOverride: member.titleLayout
                )
                precondition(plan.layout == member.titleLayout, "Resolved layout mismatch for \(member.name)")
            case .motif, .pattern:
                let decoration = PosterDecorationPlan.generate(
                    title: member.fixture.title,
                    seed: member.seed,
                    paletteVersion: member.paletteVersion
                )
                if let motif = member.motif {
                    precondition(decoration.motif == motif, "Motif mismatch for \(member.name)")
                }
                if let pattern = member.pattern {
                    precondition(decoration.pattern == pattern, "Pattern mismatch for \(member.name)")
                }
            }
        }
    }

    private static func makeMembers() -> [ComparedMember] {
        var result: [ComparedMember] = []
        for (index, layout) in PosterTitleLayout.allCases.enumerated() {
            let fixture = compatibleFixture(for: layout, index: index)
            let envelope = PosterTitleGeometry.normalizedSafeRect(layout: layout, variation: 0)
            let area = envelope.width * envelope.height
            result.append(ComparedMember(
                id: "layout-\(layout.rawValue)",
                kind: .titleLayout,
                name: layout.rawValue,
                family: PosterTranslationVoiceAssignment.family(for: layout),
                fixture: fixture,
                titleLayout: layout,
                motif: nil,
                pattern: nil,
                seed: 10_100 + index,
                paletteVersion: .v2,
                quantitativeNote: String(format: "title-safe envelope %.1f%%", area * 100)
            ))
        }
        for (index, motif) in PosterMotif.allCases.enumerated() {
            let fixture = regressionFixtures[index % regressionFixtures.count]
            let seed = v1Seed(title: fixture.title, motif: motif, pattern: nil)
            result.append(ComparedMember(
                id: "motif-\(motif.rawValue)",
                kind: .motif,
                name: motif.rawValue,
                family: PosterTranslationVoiceAssignment.family(for: motif),
                fixture: fixture,
                titleLayout: .bilingualCross,
                motif: motif,
                pattern: nil,
                seed: seed,
                paletteVersion: .v1,
                quantitativeNote: motif == .none
                    ? "v1 reconstruction member; omitted by v2 selection"
                    : "existing path geometry; not a title layout"
            ))
        }
        for (index, pattern) in PosterPattern.allCases.enumerated() {
            let fixture = regressionFixtures[(index + 3) % regressionFixtures.count]
            let seed = v1Seed(title: fixture.title, motif: nil, pattern: pattern)
            result.append(ComparedMember(
                id: "pattern-\(pattern.rawValue)",
                kind: .pattern,
                name: pattern.rawValue,
                family: PosterTranslationVoiceAssignment.family(for: pattern),
                fixture: fixture,
                titleLayout: .bilingualCross,
                motif: nil,
                pattern: pattern,
                seed: seed,
                paletteVersion: .v1,
                quantitativeNote: "texture clipped inside motif; no independent anchor"
            ))
        }
        return result
    }

    private static func compatibleFixture(
        for layout: PosterTitleLayout,
        index: Int
    ) -> RegressionFixture {
        switch layout {
        case .verticalColumns, .edgeBand:
            regressionFixtures.first { $0.id == "ja" }!
        case .rightToLeftBlock:
            regressionFixtures.first { $0.id == "ar" }!
        default:
            regressionFixtures[index % regressionFixtures.count]
        }
    }

    private static func v1Seed(
        title: String,
        motif targetMotif: PosterMotif?,
        pattern targetPattern: PosterPattern?
    ) -> Int {
        for seed in 0..<100_000 {
            let plan = PosterDecorationPlan.generate(
                title: title,
                seed: seed,
                paletteVersion: .v1
            )
            let motifMatches = targetMotif.map { plan.motif == $0 } ?? (plan.motif != .none)
            let patternMatches = targetPattern.map { plan.pattern == $0 } ?? true
            if motifMatches && patternMatches { return seed }
        }
        preconditionFailure("Unable to expose requested v1 decoration member")
    }
}

private struct FullMemberComparisonBoard: View {
    private let cardWidth: CGFloat = 180

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            boardHeader(
                "BATCH 10 · FULL MEMBER COMPARISON",
                "LEFT = UNIFORM B / COMPACT MEDIUM · RIGHT = FAMILY PROPOSAL · RESEARCH ONLY"
            )
            HStack(spacing: 18) {
                Text("MEMBER / FAMILY")
                    .frame(width: 218, alignment: .leading)
                Text("CURRENT · B")
                    .frame(width: cardWidth)
                Text("PROPOSED")
                    .frame(width: cardWidth)
            }
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            ForEach(ProposalCatalog.members) { member in
                HStack(alignment: .top, spacing: 18) {
                    memberLabel(member)
                        .frame(width: 218, height: cardWidth / 0.75, alignment: .topLeading)
                    ProposalCover(member: member, recipe: .compactMedium)
                        .frame(width: cardWidth, height: cardWidth / 0.75)
                    ProposalCover(member: member, recipe: member.family.recipe)
                        .frame(width: cardWidth, height: cardWidth / 0.75)
                }
            }
        }
        .padding(30)
        .background(wallCanvas)
    }

    private func memberLabel(_ member: ComparedMember) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(member.kind.rawValue)
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .foregroundStyle(.secondary)
            Text(member.name)
                .font(.system(size: 15, weight: .bold, design: .rounded))
            Text("\(member.family.displayLabel) → \(member.family.recipeLabel)")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
            Text(member.quantitativeNote)
                .font(.system(size: 8.5, design: .monospaced))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Text("\(member.fixture.id.uppercased()) · \(member.fixture.title) / \(member.fixture.secondary)")
                .font(.system(size: 8, design: .monospaced))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ProposalCover: View {
    let member: ComparedMember
    let recipe: PosterSecondaryStyleRecipe

    var body: some View {
        ExhibitionPosterCover(
            title: member.fixture.title,
            secondaryTitle: member.fixture.secondary,
            language: member.fixture.language,
            seed: member.seed,
            paletteVersion: member.paletteVersion,
            aspectRatio: PosterAspectRatio(width: 3, height: 4),
            layoutOverride: member.titleLayout,
            secondaryStyleRecipe: recipe
        )
    }
}

private struct ThirtyItemProposalWall: View {
    let usesFamilyProposal: Bool
    private let count = 30
    private let wallSeed = 103_030
    private let wallWidth: CGFloat = 348

    private var featured: Set<Int> {
        Set(stride(from: 0, to: count, by: 7))
    }

    private var items: [HangingWallItem<Int>] {
        (0..<count).map { HangingWallItem.generated(id: $0, isFeatured: featured.contains($0)) }
    }

    private var plan: HangingWallPlan<Int> {
        HangingWallEngine().layout(items: items, wallSeed: wallSeed, containerWidth: wallWidth)
    }

    var body: some View {
        let plan = plan
        VStack(alignment: .leading, spacing: 0) {
            header(plan: plan)
                .frame(width: wallWidth, height: 112, alignment: .topLeading)
            HangingWallSurface(plan: plan) { placement in
                let layout = PosterTitleLayout.allCases[placement.sourceIndex % PosterTitleLayout.allCases.count]
                let fixture = wallFixture(layout: layout, index: placement.sourceIndex)
                ExhibitionPosterCover(
                    title: fixture.title,
                    secondaryTitle: fixture.secondary,
                    language: fixture.language,
                    seed: 30_000 + placement.sourceIndex,
                    paletteVersion: .v2,
                    aspectRatio: PosterAspectRatio(width: 3, height: 4),
                    layoutOverride: layout,
                    secondaryStyleRecipe: usesFamilyProposal ? nil : .compactMedium,
                    visibleViewportAspectRatio: placement.width / placement.height
                )
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 22)
        .padding(.bottom, 24)
        .frame(
            width: wallWidth + 48,
            height: 22 + 112 + plan.bounds.height + 24,
            alignment: .topLeading
        )
        .background(wallCanvas)
    }

    private func header(plan: HangingWallPlan<Int>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(usesFamilyProposal ? "BATCH 10 · 30 · FAMILY PROPOSAL" : "BATCH 10 · 30 · UNIFORM B CONTROL")
                .font(.system(size: 13, weight: .bold, design: .rounded))
            Text("ROWS \(plan.rows.count)   SEED \(wallSeed)   OFFSET 5PT   VISIBLE SECONDARY \(visibleSecondaryCount(plan))")
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
            Text(histogramLine(plan.templateHistogram()))
                .font(.system(size: 8.5, weight: .medium, design: .monospaced))
            Text("T1 168PT · T2 112PT · CLEARANCE 0.75× X-HEIGHT · SAME WALL GEOMETRY")
                .font(.system(size: 8, design: .monospaced))
            Text("ARCHIVED COMPARATOR · SECONDARY PATH AND FAMILY READ FROM CORE LIBRARY")
                .font(.system(size: 8, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(Color.black.opacity(0.82))
    }

    private func visibleSecondaryCount(_ plan: HangingWallPlan<Int>) -> Int {
        plan.placements.filter { $0.width >= PosterCoverResponsivePolicy.secondaryRemovalWidth }.count
    }

    private func histogramLine(_ histogram: [HangingWallTemplateID: Int]) -> String {
        let labels: [(HangingWallTemplateID, String)] = [
            (.single, "S"), (.equalPair, "2="), (.largeSmall, "L/S"),
            (.smallLarge, "S/L"), (.triptych, "3"), (.largeStack, "L/ST"),
            (.stackLarge, "ST/L"), (.tailSingle, "TAIL"),
        ]
        return labels.map { "\($0.1):\(histogram[$0.0, default: 0])" }.joined(separator: "  ")
    }

    private func wallFixture(layout: PosterTitleLayout, index: Int) -> RegressionFixture {
        switch layout {
        case .verticalColumns, .edgeBand:
            regressionFixtures.first { $0.id == "ja" }!
        case .rightToLeftBlock:
            regressionFixtures.first { $0.id == "ar" }!
        default:
            regressionFixtures[index % regressionFixtures.count]
        }
    }
}

private struct ThirtyItemWallPair: View {
    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            ThirtyItemProposalWall(usesFamilyProposal: false)
            ThirtyItemProposalWall(usesFamilyProposal: true)
        }
        .padding(20)
        .background(wallCanvas)
    }
}

@ViewBuilder
private func boardHeader(_ title: String, _ detail: String) -> some View {
    VStack(alignment: .leading, spacing: 6) {
        Text(title)
            .font(.system(size: 18, weight: .bold, design: .rounded))
        Text(detail)
            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
            .foregroundStyle(.secondary)
    }
}

@main
private struct TenthBatchPreviewRenderer {
    @MainActor
    static func main() throws {
        ProposalCatalog.validateMembers()
        let output = URL(
            fileURLWithPath: CommandLine.arguments.dropFirst().first
                ?? "Artifacts/TenthBatchTranslationVoice",
            isDirectory: true
        )
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        try render(
            FullMemberComparisonBoard(),
            to: output.appendingPathComponent("full-member-current-vs-proposed.png")
        )
        print("- `full-member-current-vs-proposed.png`")
        try render(
            ThirtyItemProposalWall(usesFamilyProposal: false),
            to: output.appendingPathComponent("wall-30-uniform-compactMedium.png")
        )
        print("- `wall-30-uniform-compactMedium.png`")
        try render(
            ThirtyItemProposalWall(usesFamilyProposal: true),
            to: output.appendingPathComponent("wall-30-family-proposal.png")
        )
        print("- `wall-30-family-proposal.png`")
        try render(
            ThirtyItemWallPair(),
            to: output.appendingPathComponent("wall-30-side-by-side.png")
        )
        print("- `wall-30-side-by-side.png`")
        var manifestLines = [
            "# Tenth-batch translation-voice comparison artifacts",
            "",
            "Historical batch-10 comparison regenerated through the batch-11 production secondary paths. Family assignment is read from `ExhibitionPosterLayout`; this executable owns no mapping or overlay.",
            "Confirmed inputs used by every render: T1 168pt; T2 112pt; minimum clearance 0.75× secondary x-height; production vertical offset 5pt.",
            "",
            "- `full-member-current-vs-proposed.png`",
            "- `wall-30-uniform-compactMedium.png`",
            "- `wall-30-family-proposal.png`",
            "- `wall-30-side-by-side.png`",
            "",
            "Family proposal: F1 quiet field → C; F2 axial signal → A; F3 balanced geometry → B.",
            "The full-member board distinguishes 8 title layouts, 8 motifs, and 4 patterns. Decoration-member rows use frozen v1 reconstruction only so every enum case, including `none`, can be exposed without adding a production override.",
            "",
            "| Kind | Member | Family | Proposed recipe | Fixture | Seed | Palette | Evidence note |",
            "|---|---|---|---|---|---:|---|---|",
        ]
        manifestLines += ProposalCatalog.members.map { member in
            "| \(member.kind.rawValue) | `\(member.name)` | \(member.family.displayLabel) | \(member.family.recipeLabel) / `\(member.family.recipe.rawValue)` | \(member.fixture.id.uppercased()) | \(member.seed) | \(member.paletteVersion.rawValue) | \(member.quantitativeNote) |"
        }
        let manifest = manifestLines.joined(separator: "\n") + "\n"
        try manifest.write(
            to: output.appendingPathComponent("manifest.md"),
            atomically: true,
            encoding: .utf8
        )
    }

    @MainActor
    private static func render<V: View>(_ view: V, to destination: URL) throws {
        let renderer = ImageRenderer(content: view.fixedSize())
        renderer.scale = 2
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let representation = NSBitmapImageRep(data: tiff),
              let png = representation.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try png.write(to: destination, options: .atomic)
    }
}
