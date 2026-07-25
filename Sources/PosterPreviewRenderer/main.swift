import AppKit
import ExhibitionPosterLayout
import SwiftUI

private enum ArtifactCanvasToken {
    static let hex = "#FAF9F5"
    static let wallWhite = Color(
        red: 250.0 / 255.0,
        green: 249.0 / 255.0,
        blue: 245.0 / 255.0
    )
}

private struct BrandSalonGreenToken {
    let hex: String
    let red: Double
    let green: Double
    let blue: Double
    let hue: Double
    let saturation: Double
    let brightness: Double

    init?(hex input: String) {
        let normalized = input.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard normalized.count == 6, let value = UInt64(normalized, radix: 16) else { return nil }
        let red = Double((value >> 16) & 0xFF) / 255
        let green = Double((value >> 8) & 0xFF) / 255
        let blue = Double(value & 0xFF) / 255
        let color = NSColor(srgbRed: red, green: green, blue: blue, alpha: 1)
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        self.hex = "#" + normalized.uppercased()
        self.red = red
        self.green = green
        self.blue = blue
        self.hue = Double(hue) * 360
        self.saturation = Double(saturation)
        self.brightness = Double(brightness)
    }

    var color: Color { Color(red: red, green: green, blue: blue) }
}

private struct Fixture {
    let title: String
    let language: PosterLanguage
    let eyebrow: String
    let footer: String
}

private struct WallSample: Identifiable {
    let id: Int
    let fixture: Fixture
    let seed: Int
    let layout: PosterTitleLayout
    let aspectRatio: PosterAspectRatio
    let palette: PosterPalette
    let decoration: PosterDecorationPlan
    let paletteSeed: Int
    let paletteRerollCount: Int

    init(
        id: Int,
        fixture: Fixture,
        seed: Int,
        layout: PosterTitleLayout,
        aspectRatio: PosterAspectRatio,
        palette: PosterPalette,
        decoration: PosterDecorationPlan,
        paletteSeed: Int? = nil,
        paletteRerollCount: Int = 0
    ) {
        self.id = id
        self.fixture = fixture
        self.seed = seed
        self.layout = layout
        self.aspectRatio = aspectRatio
        self.palette = palette
        self.decoration = decoration
        self.paletteSeed = paletteSeed ?? seed
        self.paletteRerollCount = paletteRerollCount
    }

    var plan: PosterLayoutPlan {
        PosterLayoutEngine().plan(
            title: fixture.title,
            language: fixture.language,
            seed: seed,
            layoutOverride: layout
        )
    }
}

private enum WallOrder {
    case coverage
    case hue
    case grayscale

    var title: String {
        switch self {
        case .coverage: "V1 · B MORANDI · COVERAGE ORDER"
        case .hue: "V1 · B MORANDI · HUE ORDER"
        case .grayscale: "V1 · B MORANDI · GRAYSCALE CHECK"
        }
    }

    var subtitle: String {
        switch self {
        case .coverage:
            "50 COVERS · 8 MOTIFS · 3 PATTERNS + NONE · 10 HUE ANCHORS · paletteVersion v1"
        case .hue:
            "FINAL HUE SORT · 72–108° EXCLUDED · TITLE / DECORATION CONTRAST CHECKED"
        case .grayscale:
            "HUE-SORTED SOURCE · OKLCH L 0.560486–0.812621 · PERCEPTUAL LIGHTNESS CHECK"
        }
    }
}

private let layouts = PosterTitleLayout.allCases

private let motifPatternPairs: [(PosterMotif, PosterPattern)] = {
    var pairs: [(PosterMotif, PosterPattern)] = [(.none, .none)]
    for motif in PosterMotif.allCases where motif != .none {
        for pattern in PosterPattern.allCases {
            pairs.append((motif, pattern))
        }
    }
    return pairs
}()

private func fixture(for layout: PosterTitleLayout, index: Int) -> Fixture {
    let group = index / layouts.count
    switch layout {
    case .monumental:
        let values = [
            Fixture(title: "迴響", language: .chinese, eyebrow: "當代藝術展", footer: "上海 · 2026"),
            Fixture(title: "Mellanrum", language: .swedish, eyebrow: "SAMTIDSKONST", footer: "STOCKHOLM · 2026"),
            Fixture(title: "光景", language: .japanese, eyebrow: "現代美術展", footer: "東京 · 2026"),
            Fixture(title: "Umbral", language: .spanish, eyebrow: "ARTE CONTEMPORÁNEO", footer: "MADRID · 2026"),
            Fixture(title: "잔향", language: .korean, eyebrow: "현대미술", footer: "서울 · 2026"),
            Fixture(title: "Mellomrom", language: .norwegian, eyebrow: "SAMTIDSKUNST", footer: "OSLO · 2026"),
            Fixture(title: "Resonance", language: .english, eyebrow: "SOLO EXHIBITION", footer: "LONDON · 2026"),
        ]
        return values[group % values.count]
    case .stacked:
        let values = [
            Fixture(title: "記憶の輪郭", language: .japanese, eyebrow: "現代美術展", footer: "京都 · 2026"),
            Fixture(title: "기억 시간", language: .korean, eyebrow: "기획전", footer: "서울 · 2026"),
            Fixture(title: "Landskap i forandring", language: .norwegian, eyebrow: "KUNSTUTSTILLING", footer: "OSLO · 2026"),
            Fixture(title: "Formas de la memoria", language: .spanish, eyebrow: "EXPOSICIÓN", footer: "BARCELONA · 2026"),
            Fixture(title: "Mellan ljus och rum", language: .swedish, eyebrow: "GRUPPUTSTÄLLNING", footer: "MALMÖ · 2026"),
            Fixture(title: "流動的邊界", language: .chinese, eyebrow: "藝術計畫", footer: "臺北 · 2026"),
            Fixture(title: "The Memory Field", language: .english, eyebrow: "NEW MEDIA", footer: "BERLIN · 2026"),
        ]
        return values[group % values.count]
    case .verticalColumns:
        let values = [
            Fixture(title: "「時間」12", language: .japanese, eyebrow: "文字と空間", footer: "京都 · 2026"),
            Fixture(title: "時間的形狀", language: .chinese, eyebrow: "典藏新貌", footer: "臺北 · 2026"),
            Fixture(title: "記憶之間", language: .chinese, eyebrow: "當代藝術", footer: "香港 · 2026"),
            Fixture(title: "光の記憶", language: .japanese, eyebrow: "美術企画", footer: "金沢 · 2026"),
            Fixture(title: "城市之聲", language: .chinese, eyebrow: "聲音藝術", footer: "深圳 · 2026"),
            Fixture(title: "境界の形", language: .japanese, eyebrow: "ART PROJECT", footer: "東京 · 2026"),
            Fixture(title: "山水之後", language: .chinese, eyebrow: "水墨新貌", footer: "杭州 · 2026"),
        ]
        return values[group % values.count]
    case .splitGrid:
        let values = [
            Fixture(title: "기억 시간 흐르는 형태", language: .korean, eyebrow: "현대미술 기획전", footer: "서울 · 2026"),
            Fixture(title: "ศิลปะ เวลา ความทรงจำ", language: .thai, eyebrow: "นิทรรศการศิลปะ", footer: "กรุงเทพฯ · 2026"),
            Fixture(title: "循環城市未完成明日檔案", language: .chinese, eyebrow: "建築與藝術", footer: "深圳 · 2026"),
            Fixture(title: "Form Space Memory Light", language: .english, eyebrow: "GROUP EXHIBITION", footer: "NEW YORK · 2026"),
            Fixture(title: "시간 경계 도시 기록", language: .korean, eyebrow: "아카이브 전시", footer: "부산 · 2026"),
            Fixture(title: "Archivo paisaje cuerpo memoria", language: .spanish, eyebrow: "ARTE ACTUAL", footer: "MÉXICO · 2026"),
            Fixture(title: "ศิลปะ เมือง แสง เสียง", language: .thai, eyebrow: "ศิลปะร่วมสมัย", footer: "เชียงใหม่ · 2026"),
        ]
        return values[group % values.count]
    case .edgeBand:
        let values = [
            Fixture(title: "RESONANCE", language: .english, eyebrow: "SOLO EXHIBITION", footer: "LONDON · 2026"),
            Fixture(title: "MINNE", language: .swedish, eyebrow: "SAMTIDSKONST", footer: "UMEÅ · 2026"),
            Fixture(title: "PAISAJE", language: .spanish, eyebrow: "ARTE ACTUAL", footer: "MADRID · 2026"),
            Fixture(title: "LANDSKAP", language: .norwegian, eyebrow: "KUNST", footer: "BERGEN · 2026"),
            Fixture(title: "MEMORY", language: .english, eyebrow: "NEW MEDIA", footer: "BERLIN · 2026"),
            Fixture(title: "FRAMTID", language: .swedish, eyebrow: "UTSTÄLLNING", footer: "GÖTEBORG · 2026"),
            Fixture(title: "FORMA", language: .spanish, eyebrow: "ESCULTURA", footer: "VALENCIA · 2026"),
        ]
        return values[group % values.count]
    case .bilingualCross:
        let values = [
            Fixture(title: "未來 Future 記憶 Memory", language: .chineseEnglish, eyebrow: "CONTEMPORARY ART", footer: "TAIPEI · 2026"),
            Fixture(title: "境界 Border 光 Light", language: .japaneseEnglish, eyebrow: "ART PROJECT", footer: "KYOTO · 2026"),
            Fixture(title: "流動 Flow 城市 City", language: .chineseEnglish, eyebrow: "URBAN ART", footer: "SHANGHAI · 2026"),
            Fixture(title: "記憶 Memory 時間 Time", language: .japaneseEnglish, eyebrow: "MEDIA ART", footer: "TOKYO · 2026"),
            Fixture(title: "明日 Tomorrow 檔案 Archive", language: .chineseEnglish, eyebrow: "ARCHIVE PROJECT", footer: "HONG KONG · 2026"),
            Fixture(title: "風景 Landscape 以後 After", language: .japaneseEnglish, eyebrow: "CONTEMPORARY ART", footer: "OSAKA · 2026"),
            Fixture(title: "邊界 Border 之間 Between", language: .chineseEnglish, eyebrow: "GROUP EXHIBITION", footer: "TAIPEI · 2026"),
        ]
        return values[group % values.count]
    case .rightToLeftBlock:
        let values = [
            Fixture(title: "أصداء المكان", language: .arabic, eyebrow: "معرض الفن المعاصر", footer: "دبي · ٢٠٢٦"),
            Fixture(title: "ما وراء الضوء", language: .arabic, eyebrow: "الفن المعاصر", footer: "الدوحة · ٢٠٢٦"),
            Fixture(title: "ذاكرة المدينة", language: .arabic, eyebrow: "معرض جماعي", footer: "بيروت · ٢٠٢٦"),
            Fixture(title: "حدود متحركة", language: .arabic, eyebrow: "الفن الجديد", footer: "الشارقة · ٢٠٢٦"),
            Fixture(title: "شكل الزمن", language: .arabic, eyebrow: "مشروع فني", footer: "القاهرة · ٢٠٢٦"),
            Fixture(title: "صوت الغياب", language: .arabic, eyebrow: "فن معاصر", footer: "عمّان · ٢٠٢٦"),
            Fixture(title: "بين الضوء والظل", language: .arabic, eyebrow: "معرض فني", footer: "الرياض · ٢٠٢٦"),
        ]
        return values[group % values.count]
    case .denseEditorial:
        let values = [
            Fixture(title: "The Shape of Time and Other Possible Futures", language: .english, eyebrow: "GROUP EXHIBITION", footer: "GALLERY 04 · 2026"),
            Fixture(title: "Los límites invisibles de la memoria y del paisaje", language: .spanish, eyebrow: "EXPOSICIÓN COLECTIVA", footer: "MADRID · 2026"),
            Fixture(title: "ศิลปะแห่งเวลาและความทรงจำที่เปลี่ยนแปลง", language: .thai, eyebrow: "ศิลปะร่วมสมัย", footer: "เชียงใหม่ · 2026"),
            Fixture(title: "Mellanrummets långa berättelse om ljus och tid", language: .swedish, eyebrow: "SAMTIDSKONST", footer: "STOCKHOLM · 2026"),
            Fixture(title: "Landskap i langsom forandring gjennom tid og minne", language: .norwegian, eyebrow: "KUNSTUTSTILLING", footer: "OSLO · 2026"),
            Fixture(title: "Archives of a City That Has Not Yet Arrived", language: .english, eyebrow: "RESEARCH EXHIBITION", footer: "CHICAGO · 2026"),
            Fixture(title: "Cartografías para un futuro todavía desconocido", language: .spanish, eyebrow: "ARTE CONTEMPORÁNEO", footer: "BOGOTÁ · 2026"),
        ]
        return values[group % values.count]
    }
}

private func makeSamples() -> [WallSample] {
    let base = (0..<50).map { index in
        let layout = layouts[index % layouts.count]
        let fixture = fixture(for: layout, index: index)
        let seed = 37 &+ index &* 104_729
        return WallSample(
            id: index + 1,
            fixture: fixture,
            seed: seed,
            layout: layout,
            aspectRatio: index.isMultiple(of: 5) ? .landscapeFourToThree : .portraitTwoToThree,
            palette: .mutedPalette(title: fixture.title, seed: seed, paletteVersion: .v2),
            decoration: .generate(title: fixture.title, seed: seed, paletteVersion: .v2)
        )
    }
    return presentationResolvedSamples(base) { input, paletteSeed in
        .mutedPalette(title: input.title, seed: paletteSeed, paletteVersion: .v2)
    }
}

private func presentationResolvedSamples(
    _ samples: [WallSample],
    makePalette: (PosterPresentationPaletteInput, Int) -> PosterPalette
) -> [WallSample] {
    let inputs = samples.map {
        PosterPresentationPaletteInput(title: $0.fixture.title, seed: $0.seed)
    }
    let results = PosterPresentationPaletteResolver.resolve(inputs, makePalette: makePalette)
    return zip(samples, results).map { sample, result in
        WallSample(
            id: sample.id,
            fixture: sample.fixture,
            seed: sample.seed,
            layout: sample.layout,
            aspectRatio: sample.aspectRatio,
            palette: result.palette,
            decoration: sample.decoration,
            paletteSeed: result.paletteSeed,
            paletteRerollCount: result.rerollCount
        )
    }
}

private struct ParameterCell: View {
    let sample: WallSample

    private var parameters: PosterQAParameters {
        PosterQAParameters(
            id: sample.id,
            seed: sample.seed,
            palette: sample.palette,
            decoration: sample.decoration,
            plan: sample.plan,
            aspectRatio: sample.aspectRatio
        )
    }

    var body: some View {
        VStack(spacing: 5) {
            ExhibitionPosterCover(
                title: sample.fixture.title,
                eyebrow: sample.fixture.eyebrow,
                footer: sample.fixture.footer,
                language: sample.fixture.language,
                seed: sample.seed,
                palette: sample.palette,
                aspectRatio: sample.aspectRatio,
                layoutOverride: sample.layout
            )
            .frame(
                width: sample.aspectRatio == .landscapeFourToThree ? 164 : 126,
                height: sample.aspectRatio == .landscapeFourToThree ? 123 : 189
            )

            VStack(alignment: .leading, spacing: 1) {
                ForEach(Array(parameters.formattedLines.enumerated()), id: \.offset) { _, line in
                    Text(line + (line == parameters.formattedLines.last
                        ? " · ps\(sample.paletteSeed)/r\(sample.paletteRerollCount)"
                        : ""))
                }
            }
            .font(.system(size: 7.2, weight: .medium, design: .monospaced))
            .foregroundStyle(.black.opacity(0.68))
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .frame(width: 174, alignment: .leading)
        }
        .frame(width: 176, height: 237, alignment: .center)
    }
}

private struct FiftyCoverWall: View {
    let order: WallOrder
    let samples: [WallSample]
    var heading: String? = nil
    var detail: String? = nil
    var statistics: String? = nil

    private var displayedSamples: [WallSample] {
        switch order {
        case .coverage, .grayscale:
            samples
        case .hue:
            samples.sorted {
                ($0.palette.hueDegrees ?? 0, $0.id) < ($1.palette.hueDegrees ?? 0, $1.id)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                Text(heading ?? order.title)
                    .font(.system(size: 25, weight: .black))
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(detail ?? order.subtitle)
                    if let statistics {
                        Text(statistics)
                    }
                }
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(.black.opacity(0.56))
            }
            LazyVGrid(
                columns: Array(repeating: GridItem(.fixed(176), spacing: 10), count: 10),
                spacing: 12
            ) {
                ForEach(displayedSamples) { sample in
                    ParameterCell(sample: sample)
                }
            }
        }
        .padding(24)
        .background(ArtifactCanvasToken.wallWhite)
        .grayscale(order == .grayscale ? 1 : 0)
    }
}

private func wallStatistics(_ samples: [WallSample]) -> String {
    var layerCounts: [String: Int] = [:]
    var hueBins = Array(repeating: 0, count: 12)
    var excludedHueCount = 0
    var uniqueBackgrounds = Set<String>()
    var totalRerolls = 0
    for sample in samples {
        layerCounts[sample.palette.layer?.rawValue ?? "single", default: 0] += 1
        if let hue = sample.palette.hueDegrees {
            let bin = min(11, max(0, Int(hue / 30)))
            hueBins[bin] += 1
            let isExcluded: Bool
            if sample.palette.scheme == .layeredV2, let layer = sample.palette.layer {
                isExcluded = PosterPaletteV2Specification.configuration.containsExcludedHue(
                    hue,
                    for: layer
                )
            } else {
                isExcluded = PosterPaletteV1Specification.excludedHueRanges.contains {
                    $0.contains(hue)
                }
            }
            if isExcluded { excludedHueCount += 1 }
        }
        if let hsb = sample.palette.backgroundHSB {
            uniqueBackgrounds.insert(String(
                format: "%.6f/%.6f/%.6f",
                hsb.hueDegrees,
                hsb.saturation,
                hsb.brightness
            ))
        }
        totalRerolls += sample.paletteRerollCount
    }
    let layers = layerCounts.keys.sorted().map {
        "\($0.prefix(1).uppercased())\(layerCounts[$0, default: 0])"
    }.joined(separator: " ")
    let histogram = hueBins.map(String.init).joined(separator: "/")
    let alignments = alignmentCounts(samples)
    return "LAYERS \(layers) · HUE[30°] \(histogram) · ALIGN C/L/T \(alignments.center)/\(alignments.leading)/\(alignments.trailing) · EXCLUDED \(excludedHueCount) · UNIQUE \(uniqueBackgrounds.count)/\(samples.count) · REROLLS \(totalRerolls)"
}

private func alignmentCounts(_ samples: [WallSample]) -> (
    center: Int,
    leading: Int,
    trailing: Int
) {
    var result = (center: 0, leading: 0, trailing: 0)
    for sample in samples {
        switch sample.plan.alignment {
        case .center: result.center += 1
        case .leading: result.leading += 1
        case .trailing: result.trailing += 1
        }
    }
    return result
}

private struct AlignmentDistributionComparison: View {
    let samples: [WallSample]
    private let reference = [
        (PosterTitleAlignment.center, 306, "CENTER"),
        (.leading, 147, "LEADING"),
        (.trailing, 97, "TRAILING"),
    ]

    private var actual: [PosterTitleAlignment: Int] {
        Dictionary(grouping: samples.map { $0.plan.alignment }, by: { $0 })
            .mapValues(\.count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("ALIGNMENT DISTRIBUTION RECONCILIATION")
                .font(.system(size: 29, weight: .black))
            Text("LAYOUTRULES 550-POSTER REFERENCE ↔ ACTUAL 50-COVER V2 WALL · CANVAS \(ArtifactCanvasToken.hex)")
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(.black.opacity(0.60))
            ForEach(reference, id: \.0) { alignment, referenceCount, label in
                let referenceFraction = Double(referenceCount) / 550.0
                let actualCount = actual[alignment, default: 0]
                let actualFraction = Double(actualCount) / Double(samples.count)
                VStack(alignment: .leading, spacing: 7) {
                    Text(String(
                        format: "%@ · REF %d/550 %.1f%% · WALL %d/50 %.1f%% · Δ %+.1f pp",
                        label,
                        referenceCount,
                        referenceFraction * 100,
                        actualCount,
                        actualFraction * 100,
                        (actualFraction - referenceFraction) * 100
                    ))
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    HStack(spacing: 12) {
                        distributionBar(fraction: referenceFraction, color: .black.opacity(0.32))
                        distributionBar(fraction: actualFraction, color: .black.opacity(0.78))
                    }
                }
            }
            Text("TOP: 550-SAMPLE REFERENCE · BOTTOM: ACTUAL RENDER PLAN · NO ALIGNMENT OVERRIDES")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.black.opacity(0.50))
        }
        .padding(34)
        .frame(width: 1_240, height: 500, alignment: .topLeading)
        .background(ArtifactCanvasToken.wallWhite)
    }

    private func distributionBar(fraction: Double, color: Color) -> some View {
        ZStack(alignment: .leading) {
            Rectangle().fill(.black.opacity(0.06))
            Rectangle().fill(color).frame(width: 1_050 * fraction)
        }
        .frame(width: 1_050, height: 17)
    }
}

private struct LayerHueStrip: View {
    let layer: PosterPaletteLayer
    let saturation: Double
    let brightness: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("\(layer.rawValue.uppercased()) LAYER · RAW 0–360° HUE STUDY")
                .font(.system(size: 27, weight: .black))
            Text(String(
                format: "HSB S %.2f · B %.2f · STEP 2° · 50–130° INCLUDED · HUMAN EXCLUSION REVIEW · CANVAS %@",
                saturation,
                brightness,
                ArtifactCanvasToken.hex
            ))
            .font(.system(size: 12, weight: .semibold, design: .monospaced))
            Canvas { context, size in
                let degrees = Array(stride(from: 0, to: 360, by: 2))
                let width = size.width / Double(degrees.count)
                for (index, degree) in degrees.enumerated() {
                    let rect = CGRect(
                        x: Double(index) * width,
                        y: 30,
                        width: width + 0.5,
                        height: size.height - 30
                    )
                    context.fill(
                        Path(rect),
                        with: .color(Color(
                            hue: Double(degree) / 360.0,
                            saturation: saturation,
                            brightness: brightness
                        ))
                    )
                }
                for degree in stride(from: 0, through: 360, by: 20) {
                    let x = min(size.width - 1, Double(degree) / 360.0 * size.width)
                    context.stroke(
                        Path(CGRect(x: x, y: 24, width: 1, height: 8)),
                        with: .color(.black.opacity(0.55)),
                        lineWidth: 1
                    )
                    context.draw(
                        Text("\(degree)°")
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.black.opacity(0.65)),
                        at: CGPoint(x: min(size.width - 18, max(18, x)), y: 9)
                    )
                }
            }
            .frame(width: 1_440, height: 165)
        }
        .padding(28)
        .background(ArtifactCanvasToken.wallWhite)
    }
}

private struct DeepForestBrandComparison: View {
    let brand: BrandSalonGreenToken?
    private let hueSamples = Array(stride(from: 102, through: 130, by: 4))
    private let midpointSaturation = 0.38
    private let maximumSaturation = 0.48
    private let brightness = 0.46

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("DEEP FOREST GREEN ↔ BRAND SALON GREEN")
                .font(.system(size: 28, weight: .black))
            Text("DEEP RELEASED ARC 100–130° · PRODUCTION HSB MID/MAX SATURATION · CANVAS \(ArtifactCanvasToken.hex)")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.black.opacity(0.58))
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 10) {
                    forestRow(label: "DEEP MID · S 0.38 · B 0.46", saturation: midpointSaturation)
                    forestRow(label: "DEEP MAX S · S 0.48 · B 0.46", saturation: maximumSaturation)
                }
                VStack(alignment: .leading, spacing: 10) {
                    if let brand {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(brand.color)
                            .frame(width: 330, height: 210)
                        Text(String(
                            format: "BRAND %@ · H %.1f° · S %.3f · B %.3f",
                            brand.hex,
                            brand.hue,
                            brand.saturation,
                            brand.brightness
                        ))
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        Text(String(
                            format: "SATURATION GAP VS DEEP MAX: %+.3f",
                            brand.saturation - maximumSaturation
                        ))
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                    } else {
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [9, 7]))
                            .foregroundStyle(.black.opacity(0.28))
                            .frame(width: 330, height: 210)
                            .overlay {
                                Text("BRAND SALON GREEN\nTOKEN REQUIRED")
                                    .multilineTextAlignment(.center)
                                    .font(.system(size: 18, weight: .black, design: .monospaced))
                                    .foregroundStyle(.black.opacity(0.48))
                            }
                        Text("Set BRAND_SALON_GREEN_HEX=#RRGGBB")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                    }
                }
            }
        }
        .padding(30)
        .background(ArtifactCanvasToken.wallWhite)
    }

    private func forestRow(label: String, saturation: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
            HStack(spacing: 0) {
                ForEach(hueSamples, id: \.self) { hue in
                    Rectangle()
                        .fill(Color(
                            hue: Double(hue) / 360,
                            saturation: saturation,
                            brightness: brightness
                        ))
                        .frame(width: 74, height: 82)
                        .overlay(alignment: .bottom) {
                            Text("\(hue)°")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.82))
                                .padding(.bottom, 5)
                        }
                }
            }
        }
    }
}

private struct SemanticBreakCase: Identifiable {
    let id: String
    let title: String
    let language: PosterLanguage
    let layout: PosterTitleLayout
}

private struct SemanticBreakCaseWall: View {
    private let cases: [SemanticBreakCase] = [
        SemanticBreakCase(id: "zh-4-city", title: "城市之聲", language: .chinese, layout: .stacked),
        SemanticBreakCase(id: "ja-4-boundary", title: "境界の光", language: .japanese, layout: .stacked),
        SemanticBreakCase(id: "zh-4-memory", title: "記憶之間", language: .chinese, layout: .splitGrid),
        SemanticBreakCase(id: "zh-4-indivisible", title: "山鳴谷應", language: .chinese, layout: .stacked),
        SemanticBreakCase(id: "zh-5-voice", title: "城市之聲音", language: .chinese, layout: .splitGrid),
        SemanticBreakCase(id: "zh-5-shape", title: "記憶的形狀", language: .chinese, layout: .stacked),
        SemanticBreakCase(id: "zh-7-flow", title: "流動城市之聲音", language: .chinese, layout: .splitGrid),
        SemanticBreakCase(id: "zh-7-light", title: "記憶之間的光景", language: .chinese, layout: .stacked),
    ]
    private let engine = PosterLayoutEngine()

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("SEMANTIC CJK BREAK REGRESSION · 45-3")
                .font(.system(size: 28, weight: .black))
            Text("ACTUAL ENGINE CHUNKS · ORPHAN AVOIDANCE PRECEDES PARTICLE PREFERENCE · CANVAS \(ArtifactCanvasToken.hex)")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.black.opacity(0.58))
            LazyVGrid(
                columns: Array(repeating: GridItem(.fixed(300), spacing: 16), count: 4),
                spacing: 18
            ) {
                ForEach(Array(cases.enumerated()), id: \.element.id) { index, item in
                    let seed = 4_500 + index
                    let plan = engine.plan(
                        title: item.title,
                        language: item.language,
                        seed: seed,
                        layoutOverride: item.layout
                    )
                    VStack(alignment: .leading, spacing: 7) {
                        ExhibitionPosterCover(
                            title: item.title,
                            eyebrow: "SEMANTIC BREAK",
                            footer: item.id,
                            language: item.language,
                            seed: seed,
                            paletteVersion: .v2,
                            aspectRatio: .landscapeFourToThree,
                            layoutOverride: item.layout
                        )
                        .frame(width: 300, height: 225)
                        Text("\(item.title) → \(plan.chunks.joined(separator: " / "))")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
            }
        }
        .padding(28)
        .background(ArtifactCanvasToken.wallWhite)
    }
}

private struct ProductionPatternSample: View {
    let sample: WallSample

    var body: some View {
        ExhibitionPosterCover(
            title: sample.fixture.title,
            eyebrow: sample.fixture.eyebrow,
            footer: sample.fixture.footer,
            language: sample.fixture.language,
            seed: sample.seed,
            palette: sample.palette,
            aspectRatio: .landscapeFourToThree,
            layoutOverride: sample.layout
        )
        .frame(width: 320, height: 240)
    }
}

private struct ContinuousHueStudy: View {
    let showsCandidateExclusion: Bool

    private let lightness = (
        PosterPalette.v2BackgroundLightnessRange.lowerBound
            + PosterPalette.v2BackgroundLightnessRange.upperBound
    ) / 2
    private let chroma = (
        PosterPalette.v2MorandiChromaRange.lowerBound
            + PosterPalette.v2MorandiChromaRange.upperBound
    ) / 2

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(showsCandidateExclusion
                ? "V2 CONTINUOUS HUE STUDY · HUMAN REVIEW EXCLUSION 72–108°"
                : "V2 CONTINUOUS HUE STUDY · NO EXCLUSION APPLIED")
                .font(.system(size: 24, weight: .black))
            Text(String(format: "OKLCH L %.6f · C %.6f · 0–359°", lightness, chroma))
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
            Canvas { context, size in
                let width = size.width / 360
                for degree in 0..<360 {
                    let color = PosterPalette.color(
                        oklch: PosterOKLCH(
                            lightness: lightness,
                            chroma: chroma,
                            hueDegrees: Double(degree)
                        )
                    )
                    context.fill(
                        Path(CGRect(x: Double(degree) * width, y: 0, width: width + 0.5, height: size.height)),
                        with: .color(color)
                    )
                }
                if showsCandidateExclusion,
                   let exclusion = PosterPalette.v2ExcludedHueRanges.first {
                    let rect = CGRect(
                        x: exclusion.lowerBound * width,
                        y: 1,
                        width: (exclusion.upperBound - exclusion.lowerBound) * width,
                        height: size.height - 2
                    )
                    context.stroke(Path(rect), with: .color(.red), lineWidth: 5)
                }
            }
            .frame(width: 1_440, height: 180)
            HStack(spacing: 0) {
                ForEach(Array(stride(from: 0, through: 330, by: 30)), id: \.self) { degree in
                    Text("\(degree)°")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .frame(width: 120, alignment: .leading)
                }
            }
            Text(String(
                format: "REFERENCE SAGE %.3f° · REFERENCE BLUE %.3f°",
                PosterPalette.referenceSageOKLCH.hueDegrees,
                PosterPalette.referenceBlueOKLCH.hueDegrees
            ))
            .font(.system(size: 11, weight: .bold, design: .monospaced))
        }
        .padding(24)
        .background(Color.white)
    }
}

private struct FourSchemeComparisonOverview: View {
    let panels: [(PosterPaletteScheme, [WallSample])]

    var body: some View {
        HStack(spacing: 12) {
            ForEach(panels, id: \.0) { scheme, samples in
                FiftyCoverWall(
                    order: .coverage,
                    samples: samples,
                    heading: scheme.displayName,
                    detail: comparisonSubtitle(for: scheme)
                )
                .scaleEffect(0.35)
                .frame(width: 665, height: 464)
            }
        }
        .padding(18)
        .background(Color(red: 0.82, green: 0.81, blue: 0.78))
    }
}

private enum ContextTheme {
    static let cream = Color(red: 0.965, green: 0.949, blue: 0.910)
    static let ink = Color(red: 0.105, green: 0.100, blue: 0.088)
    static let secondaryInk = ink.opacity(0.54)
    static let divider = ink.opacity(0.13)
}

private struct ContextGeneratedCover {
    let title: String
    let language: PosterLanguage
    let eyebrow: String
    let footer: String
    let seed: Int
    let layout: PosterTitleLayout
}

private enum ContextCoverSource {
    case generated(ContextGeneratedCover)
    case reference(NSImage)
}

private struct ContextListItem: Identifiable {
    let id: String
    let title: String
    let detail: String
    let date: String
    let source: ContextCoverSource
}

private struct ProductionContextScenario: View {
    let scheme: PosterPaletteScheme
    let items: [ContextListItem]

    private var paletteSeedsByItemID: [String: Int] {
        let generated = items.compactMap { item -> (String, PosterPresentationPaletteInput)? in
            guard case .generated(let fixture) = item.source else { return nil }
            return (item.id, PosterPresentationPaletteInput(title: fixture.title, seed: fixture.seed))
        }
        let resolved = PosterPresentationPaletteResolver.resolve(generated.map(\.1)) { input, seed in
            if scheme == .layeredV2 {
                return .mutedPalette(title: input.title, seed: seed, paletteVersion: .v2)
            }
            return .mutedPalette(title: input.title, seed: seed, paletteVersion: .v1)
        }
        return Dictionary(uniqueKeysWithValues: zip(generated, resolved).map {
            ($0.0.0, $0.1.paletteSeed)
        })
    }

    var body: some View {
        HStack(spacing: 0) {
            ContextSidebar(scheme: scheme)
            Rectangle()
                .fill(ContextTheme.divider)
                .frame(width: 1)
            VStack(alignment: .leading, spacing: 0) {
                ContextHeader(scheme: scheme)
                Rectangle()
                    .fill(ContextTheme.divider)
                    .frame(height: 1)
                VStack(spacing: 0) {
                    ForEach(items) { item in
                        ContextListRow(
                            item: item,
                            scheme: scheme,
                            paletteSeed: paletteSeedsByItemID[item.id]
                        )
                        if item.id != items.last?.id {
                            Rectangle()
                                .fill(ContextTheme.divider)
                                .frame(height: 1)
                        }
                    }
                }
                .padding(.horizontal, 34)
                Spacer(minLength: 0)
            }
        }
        .frame(width: 1_280, height: 1_480)
        .background(ContextTheme.cream)
        .foregroundStyle(ContextTheme.ink)
    }
}

private struct ContextSidebar: View {
    let scheme: PosterPaletteScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("EXHIBIT")
                .font(.system(size: 28, weight: .black, design: .default))
                .tracking(-1.2)
            Text("COLLECTIONS & EXHIBITIONS")
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(ContextTheme.secondaryInk)
                .padding(.top, 4)

            VStack(alignment: .leading, spacing: 22) {
                Label("本週展覽", systemImage: "rectangle.stack.fill")
                    .fontWeight(.bold)
                Label("正在展出", systemImage: "circle.grid.2x2")
                Label("即將開始", systemImage: "calendar")
                Label("已收藏", systemImage: "bookmark")
            }
            .font(.system(size: 15, weight: .medium))
            .padding(.top, 74)

            Spacer()

            VStack(alignment: .leading, spacing: 7) {
                Text("PALETTE CANDIDATE")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(ContextTheme.secondaryInk)
                Text(scheme == .layeredV2 ? "A · LAYERED V2" : "B · SINGLE-BAND V1")
                    .font(.system(size: 16, weight: .bold))
                Text("4:3 cards · no shadow")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(ContextTheme.secondaryInk)
            }
        }
        .padding(.horizontal, 30)
        .padding(.vertical, 38)
        .frame(width: 250, alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .leading)
    }
}

private struct ContextHeader: View {
    let scheme: PosterPaletteScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("本週展覽")
                    .font(.system(size: 42, weight: .black))
                Spacer()
                Text("上海 · 2026 JUL")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(ContextTheme.secondaryInk)
            }
            Text("生產情境裁決 · \(scheme.displayName) · GENERATED 與真實海報交錯排列")
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(ContextTheme.secondaryInk)
            HStack(spacing: 10) {
                ContextFilter(text: "全部", selected: true)
                ContextFilter(text: "附近", selected: false)
                ContextFilter(text: "本月", selected: false)
            }
            .padding(.top, 8)
        }
        .padding(.horizontal, 34)
        .padding(.vertical, 34)
    }
}

private struct ContextFilter: View {
    let text: String
    let selected: Bool

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, 15)
            .padding(.vertical, 8)
            .foregroundStyle(selected ? ContextTheme.cream : ContextTheme.ink)
            .background(selected ? ContextTheme.ink : Color.clear)
            .overlay {
                Capsule().stroke(ContextTheme.divider, lineWidth: selected ? 0 : 1)
            }
            .clipShape(Capsule())
    }
}

private struct ContextListRow: View {
    let item: ContextListItem
    let scheme: PosterPaletteScheme
    let paletteSeed: Int?

    var body: some View {
        HStack(spacing: 28) {
            ContextCoverThumbnail(
                source: item.source,
                scheme: scheme,
                paletteSeed: paletteSeed
            )
            VStack(alignment: .leading, spacing: 10) {
                Text(sourceLabel)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(ContextTheme.secondaryInk)
                Text(item.title)
                    .font(.system(size: 23, weight: .bold))
                    .lineLimit(2)
                Text(item.detail)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(ContextTheme.secondaryInk)
                    .lineLimit(2)
                Text(item.date)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .padding(.top, 3)
            }
            Spacer(minLength: 12)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(ContextTheme.secondaryInk)
        }
        .frame(height: 158)
    }

    private var sourceLabel: String {
        switch item.source {
        case .generated:
            "GENERATED · \(scheme == .layeredV2 ? "A LAYERED" : "B SINGLE")"
        case .reference:
            "REAL POSTER · REFERENCE"
        }
    }
}

private struct ContextCoverThumbnail: View {
    let source: ContextCoverSource
    let scheme: PosterPaletteScheme
    let paletteSeed: Int?

    var body: some View {
        Group {
            switch source {
            case .generated(let fixture):
                let resolvedPaletteSeed = paletteSeed ?? fixture.seed
                ExhibitionPosterCover(
                    title: fixture.title,
                    eyebrow: fixture.eyebrow,
                    footer: fixture.footer,
                    language: fixture.language,
                    seed: fixture.seed,
                    paletteVersion: .v2,
                    palette: scheme == .layeredV2
                        ? .mutedPalette(
                            title: fixture.title,
                            seed: resolvedPaletteSeed,
                            paletteVersion: .v2
                        )
                        : .mutedPalette(
                            title: fixture.title,
                            seed: resolvedPaletteSeed,
                            paletteVersion: .v1
                    ),
                    aspectRatio: .landscapeFourToThree,
                    layoutOverride: fixture.layout
                )
            case .reference(let image):
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
            }
        }
        .frame(width: 192, height: 144)
        .clipped()
        .overlay {
            Rectangle().stroke(ContextTheme.ink.opacity(0.16), lineWidth: 1)
        }
    }
}

private func makeContextItems(workspaceDirectory: URL) throws -> [ContextListItem] {
    func reference(_ relativePath: String) throws -> NSImage {
        let url = workspaceDirectory.appendingPathComponent(relativePath)
        guard let image = NSImage(contentsOf: url) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return image
    }

    return [
        ContextListItem(
            id: "generated-zh",
            title: "流動的邊界",
            detail: "城市、聲音與新媒體藝術計畫 · 上海當代館",
            date: "JUL 19 — OCT 06, 2026",
            source: .generated(ContextGeneratedCover(
                title: "流動的邊界",
                language: .chinese,
                eyebrow: "藝術計畫",
                footer: "上海 · 2026",
                seed: 41,
                layout: .stacked
            ))
        ),
        ContextListItem(
            id: "reference-ko",
            title: "평범한 세계 · Art & Poem",
            detail: "真實海報縮圖 · 韓文／英文參考樣本",
            date: "REFERENCE COLLECTION · KO 011",
            source: .reference(try reference("Posters/ko/ko_011.jpg"))
        ),
        ContextListItem(
            id: "generated-ja-en",
            title: "境界 Border 光 Light",
            detail: "空間與感知的雙語展覽 · 京都藝術中心",
            date: "AUG 02 — NOV 18, 2026",
            source: .generated(ContextGeneratedCover(
                title: "境界 Border 光 Light",
                language: .japaneseEnglish,
                eyebrow: "ART PROJECT",
                footer: "KYOTO · 2026",
                seed: 73,
                layout: .bilingualCross
            ))
        ),
        ContextListItem(
            id: "reference-es",
            title: "El mundo en un escenario",
            detail: "真實海報縮圖 · 西班牙文參考樣本",
            date: "REFERENCE COLLECTION · ES 005",
            source: .reference(try reference("Posters/es/es_005.jpg"))
        ),
        ContextListItem(
            id: "generated-ar",
            title: "بين الضوء والظل",
            detail: "معرض الفن المعاصر · دبي",
            date: "SEP 12 — DEC 09, 2026",
            source: .generated(ContextGeneratedCover(
                title: "بين الضوء والظل",
                language: .arabic,
                eyebrow: "معرض الفن المعاصر",
                footer: "دبي · ٢٠٢٦",
                seed: 119,
                layout: .rightToLeftBlock
            ))
        ),
        ContextListItem(
            id: "reference-ja",
            title: "美をつくし",
            detail: "真實海報縮圖 · 日文參考樣本",
            date: "REFERENCE COLLECTION · JA-EN 012",
            source: .reference(try reference("Posters/ja_en/ja_en_012.jpg"))
        ),
        ContextListItem(
            id: "generated-en",
            title: "Archives of a City That Has Not Yet Arrived",
            detail: "Research exhibition · architecture and memory",
            date: "OCT 04, 2026 — JAN 17, 2027",
            source: .generated(ContextGeneratedCover(
                title: "Archives of a City That Has Not Yet Arrived",
                language: .english,
                eyebrow: "RESEARCH EXHIBITION",
                footer: "CHICAGO · 2026",
                seed: 211,
                layout: .denseEditorial
            ))
        ),
        ContextListItem(
            id: "reference-ar",
            title: "دعوة · معرض الفن التشكيلي",
            detail: "真實海報縮圖 · 阿拉伯文參考樣本",
            date: "REFERENCE COLLECTION · AR 010",
            source: .reference(try reference("Posters/ar/ar_010.jpg"))
        ),
    ]
}

private func comparisonSubtitle(for scheme: PosterPaletteScheme) -> String {
    switch scheme {
    case .layeredV2:
        "SAME 50 TITLE+SEED · 3:2:1 LAYERED HSB GENERATOR"
    case .neutralLowChroma:
        "SAME 50 TITLE+SEED · V2 L · C 0.005–0.015"
    case .neutralHighChroma:
        "SAME 50 TITLE+SEED · V2 L · C 0.015–0.030"
    case .morandiV2:
        "SAME 50 TITLE+SEED · REFERENCE-DERIVED L/C · DUAL INK"
    case .pastelV1:
        "SAME 50 TITLE+SEED · CURRENT LIGHT PASTEL CONTROL"
    }
}

private func recoloredSamples(
    _ samples: [WallSample],
    scheme: PosterPaletteScheme
) -> [WallSample] {
    let recolored = samples.map { sample in
        WallSample(
            id: sample.id,
            fixture: sample.fixture,
            seed: sample.seed,
            layout: sample.layout,
            aspectRatio: sample.aspectRatio,
            palette: .comparisonPalette(
                title: sample.fixture.title,
                seed: sample.seed,
                scheme: scheme
            ),
            decoration: sample.decoration
        )
    }
    return presentationResolvedSamples(recolored) { input, paletteSeed in
        switch scheme {
        case .layeredV2:
            .mutedPalette(title: input.title, seed: paletteSeed, paletteVersion: .v2)
        case .morandiV2:
            .mutedPalette(title: input.title, seed: paletteSeed, paletteVersion: .v1)
        case .neutralLowChroma, .neutralHighChroma, .pastelV1:
            .comparisonPalette(title: input.title, seed: paletteSeed, scheme: scheme)
        }
    }
}

@main
struct PosterPreviewRenderer {
    @MainActor
    static func main() throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "Artifacts")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try archivePreviousCandidates(in: directory)
        let samples = makeSamples()
        try validateCoverage(samples)

        let decisionDirectory = directory.appendingPathComponent(
            "V2LayeredDecision",
            isDirectory: true
        )
        try FileManager.default.createDirectory(at: decisionDirectory, withIntermediateDirectories: true)

        for (suffix, order) in [("color", WallOrder.coverage), ("grayscale", .grayscale)] {
            let destination = decisionDirectory.appendingPathComponent(
                "v2-layered-a-\(suffix)-50-wall.png"
            )
            try render(
                FiftyCoverWall(
                    order: order,
                    samples: samples,
                    heading: "A · V2 LAYERED GENERATOR · \(suffix.uppercased())",
                    detail: "CANVAS \(ArtifactCanvasToken.hex) · SAME 50 TITLE+SEED · LAYERED HUE EXCLUSIONS LOCKED",
                    statistics: wallStatistics(samples)
                ),
                to: destination
            )
            print(destination.path)
        }

        for (layer, saturation, brightness, filename) in [
            (PosterPaletteLayer.medium, 0.22, 0.68, "medium-layer-raw-hue-strip.png"),
            (.deep, 0.38, 0.46, "deep-layer-raw-hue-strip.png"),
        ] {
            let destination = decisionDirectory.appendingPathComponent(filename)
            try render(
                LayerHueStrip(layer: layer, saturation: saturation, brightness: brightness),
                to: destination
            )
            print(destination.path)
        }

        let alignmentDestination = decisionDirectory.appendingPathComponent(
            "alignment-distribution-reconciliation.png"
        )
        try render(
            AlignmentDistributionComparison(samples: samples),
            to: alignmentDestination
        )
        print(alignmentDestination.path)

        let semanticDestination = decisionDirectory.appendingPathComponent(
            "semantic-cjk-break-regressions.png"
        )
        try render(SemanticBreakCaseWall(), to: semanticDestination)
        print(semanticDestination.path)

        let brand = ProcessInfo.processInfo.environment["BRAND_SALON_GREEN_HEX"]
            .flatMap(BrandSalonGreenToken.init(hex:))
        let forestComparisonDestination = decisionDirectory.appendingPathComponent(
            "deep-forest-vs-brand-salon-green.png"
        )
        try render(
            DeepForestBrandComparison(brand: brand),
            to: forestComparisonDestination
        )
        print(forestComparisonDestination.path)

        let manifest = decisionDirectory.appendingPathComponent(
            "cjk-read-order-snapshot-manifest.md"
        )
        try readOrderManifest().write(to: manifest, atomically: true, encoding: .utf8)
        print(manifest.path)
    }

    private static func archivePreviousCandidates(in artifactDirectory: URL) throws {
        let destinationDirectory = artifactDirectory.appendingPathComponent(
            "PreviousCandidates",
            isDirectory: true
        )
        try FileManager.default.createDirectory(
            at: destinationDirectory,
            withIntermediateDirectories: true
        )
        let files: [(String, String)] = [
            ("LayeredPaletteComparison/single-band-v1-color-50-wall.png", "b-single-band-v1-color-50-wall.png"),
            ("LayeredPaletteComparison/single-band-v1-grayscale-50-wall.png", "b-single-band-v1-grayscale-50-wall.png"),
            ("LayeredPaletteComparison/production-context-single-band-v1-list.png", "b-single-band-v1-production-context.png"),
            ("PaletteV2Comparison/morandiV2-50-wall.png", "b-morandi-v2-legacy-wall.png"),
            ("PaletteV2Comparison/pastelV1-50-wall.png", "c-pastel-v1-legacy-wall.png"),
            ("PaletteV2Comparison/four-scheme-side-by-side.png", "legacy-four-scheme-side-by-side.png"),
        ]
        for (sourceName, destinationName) in files {
            let source = artifactDirectory.appendingPathComponent(sourceName)
            let destination = destinationDirectory.appendingPathComponent(destinationName)
            guard FileManager.default.fileExists(atPath: source.path),
                  !FileManager.default.fileExists(atPath: destination.path) else {
                continue
            }
            try FileManager.default.copyItem(at: source, to: destination)
        }
    }

    private static func readOrderManifest() -> String {
        let layouts: [PosterTitleLayout] = [
            .monumental, .stacked, .splitGrid, .edgeBand, .bilingualCross, .denseEditorial,
        ]
        let names = layouts.flatMap { layout in
            [4, 6].map { "cjk-read-order-\(layout.rawValue)-\($0)-characters.png" }
        }
        return ([
            "# CJK Read-order Snapshot Manifest",
            "",
            "All non-vertical CJK display/stack/grid layouts render engine chunks in source order. `verticalColumns` is intentionally excluded because its visual columns run right-to-left.",
            "",
        ] + names.map { "- `\($0)`" } + [
            "",
            "Canvas token for newly generated artifact walls: `\(ArtifactCanvasToken.hex)`.",
        ]).joined(separator: "\n")
    }

    private static func productionPatternSamples() -> [WallSample] {
        let configurations: [(PosterTitleLayout, PosterMotif, PosterPattern)] = [
            (.verticalColumns, .circle, .dotGrid),
            (.rightToLeftBlock, .quarterCircle, .dotGrid),
            (.splitGrid, .circle, .parallelLines),
            (.bilingualCross, .colorBand, .parallelLines),
            (.stacked, .circle, .concentricRings),
            (.denseEditorial, .quarterCircle, .concentricRings),
        ]
        return configurations.enumerated().map { index, configuration in
            let (layout, motif, pattern) = configuration
            let fixture = fixture(for: layout, index: index)
            let seed = findProductionSeed(
                title: fixture.title,
                motif: motif,
                pattern: pattern,
                start: 50_000 + index * 10_000
            )
            return WallSample(
                id: 101 + index,
                fixture: fixture,
                seed: seed,
                layout: layout,
                aspectRatio: .landscapeFourToThree,
                palette: .mutedPalette(title: fixture.title, seed: seed),
                decoration: .generate(title: fixture.title, seed: seed)
            )
        }
    }

    private static func findProductionSeed(
        title: String,
        motif: PosterMotif,
        pattern: PosterPattern,
        start: Int
    ) -> Int {
        for seed in start..<(start + 500_000) {
            let plan = PosterDecorationPlan.generate(title: title, seed: seed)
            guard plan.motif == motif,
                  plan.pattern == pattern,
                  (0.18...0.82).contains(plan.positionX),
                  (0.18...0.82).contains(plan.positionY),
                  (0.62...0.98).contains(plan.sizeScale),
                  plan.patternOpacity >= 0.12 else {
                continue
            }
            return seed
        }
        preconditionFailure("Unable to find visible production pattern sample for \(motif)/\(pattern)")
    }

    private static func validateCoverage(_ samples: [WallSample]) throws {
        let requiredPatterns = Set(PosterPattern.allCases.filter { $0 != .none })
        guard samples.allSatisfy({ $0.decoration.motif != .none }),
              samples.allSatisfy({ $0.decoration.pattern != .none }),
              Set(samples.map(\.decoration.pattern)) == requiredPatterns,
              Set(samples.map(\.layout)) == Set(PosterTitleLayout.allCases) else {
            throw CocoaError(.validationMissingMandatoryProperty)
        }
        let excluded = PosterPaletteV2Specification.configuration
        guard samples.allSatisfy({ sample in
            guard let layer = sample.palette.layer else { return false }
            return sample.palette.hueDegrees.map {
                !excluded.containsExcludedHue($0, for: layer)
            } ?? false
        }) else {
            throw CocoaError(.validationMissingMandatoryProperty)
        }
    }

    @MainActor
    private static func render<V: View>(
        _ view: V,
        to destination: URL,
        scale: CGFloat = 2
    ) throws {
        let renderer = ImageRenderer(content: view.fixedSize())
        renderer.scale = scale
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let representation = NSBitmapImageRep(data: tiff),
              let png = representation.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try png.write(to: destination, options: .atomic)
    }
}
