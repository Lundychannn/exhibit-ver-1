#!/usr/bin/env swift

import AppKit
import CoreImage
import Foundation

// Research-only renderer for correction batch 7. It reads the already-rendered,
// frozen v2 QA wall and never imports or changes the production layout engine.

private let fileManager = FileManager.default
private let scriptURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
private let projectRoot = scriptURL
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
private let sourceURL = projectRoot
    .appendingPathComponent("Artifacts/V2LayeredDecision/v2-layered-a-color-50-wall.png")
private let outputDirectory = projectRoot
    .appendingPathComponent("Artifacts/SeventhBatchHangingResearch", isDirectory: true)

private let wallWhite = NSColor(
    calibratedRed: 250.0 / 255.0,
    green: 249.0 / 255.0,
    blue: 245.0 / 255.0,
    alpha: 1
)
private let ink = NSColor(calibratedWhite: 0.10, alpha: 1)
private let mutedInk = NSColor(calibratedWhite: 0.35, alpha: 1)
private let ruleInk = NSColor(calibratedWhite: 0.18, alpha: 0.26)
private let ciContext = CIContext(options: [.useSoftwareRenderer: false])
private var currentCanvasHeight: CGFloat = 0

private enum ComparisonRule: String {
    case current = "CURRENT · TOP ALIGN + 0–10 PX OFFSET"
    case revised = "RESEARCH · ROW CENTERLINE + LEVEL"
}

private struct TemplateSpec {
    let id: String
    let widths: [CGFloat]
    let anchorIndex: Int?
}

// Seven fixed fixture members. These are a research reconstruction of the seven
// row archetypes named by the brief, not a claim that this workspace contains the
// product's missing seven-template wall implementation.
private let templates: [TemplateSpec] = [
    TemplateSpec(id: "T1", widths: [250], anchorIndex: 0),
    TemplateSpec(id: "T2", widths: [145, 145], anchorIndex: nil),
    TemplateSpec(id: "T3", widths: [205, 130], anchorIndex: 0),
    TemplateSpec(id: "T4", widths: [130, 205], anchorIndex: 1),
    TemplateSpec(id: "T5", widths: [115, 115, 115], anchorIndex: nil),
    TemplateSpec(id: "T6", widths: [185, 105, 105], anchorIndex: 0),
    TemplateSpec(id: "T7", widths: [105, 105, 185], anchorIndex: 2),
]

private struct CoverCrop {
    let id: Int
    let color: CGImage
    let grayscale: CGImage

    var aspectRatio: CGFloat {
        CGFloat(color.height) / CGFloat(color.width)
    }
}

private struct RowFixture {
    let template: TemplateSpec
    let items: [CoverCrop]
    let itemWidths: [CGFloat]
    let sequence: Int
}

private func makeBitmap(width: Int, height: Int) -> NSBitmapImageRep {
    NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: width,
        pixelsHigh: height,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bitmapFormat: [],
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
}

private func grayscaleImage(_ image: CGImage) -> CGImage {
    let input = CIImage(cgImage: image)
    let output = input.applyingFilter(
        "CIColorControls",
        parameters: [kCIInputSaturationKey: 0.0]
    )
    return ciContext.createCGImage(output, from: output.extent)!
}

private func cropCovers(from source: CGImage) throws -> [CoverCrop] {
    // Source geometry is defined by FiftyCoverWall/ParameterCell at 2×:
    // 10 columns, 176 pt cells, 10 pt horizontal gap, 12 pt row gap.
    // The header resolves to a 68 pt grid origin in the frozen artifact.
    let scale: CGFloat = 2
    var result: [CoverCrop] = []
    for index in 0..<50 {
        let row = index / 10
        let column = index % 10
        let landscape = index.isMultiple(of: 5)
        let cellX = CGFloat(24 + column * 186)
        let cellYFromTop = CGFloat(68 + row * 249)
        let width: CGFloat = landscape ? 164 : 126
        let height: CGFloat = landscape ? 123 : 189
        let insetX: CGFloat = landscape ? 6 : 25
        let insetY: CGFloat = landscape ? 36 : 3
        let x = Int((cellX + insetX) * scale)
        let top = Int((cellYFromTop + insetY) * scale)
        let pixelWidth = Int(width * scale)
        let pixelHeight = Int(height * scale)
        // CGImage.cropping uses the raster's top-left row order for this PNG.
        let y = top
        guard let crop = source.cropping(
            to: CGRect(x: x, y: y, width: pixelWidth, height: pixelHeight)
        ) else {
            throw NSError(
                domain: "SeventhBatchRenderer",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Could not crop cover \(index + 1)"]
            )
        }
        result.append(CoverCrop(id: index + 1, color: crop, grayscale: grayscaleImage(crop)))
    }
    return result
}

private func rows(for count: Int, covers: [CoverCrop]) -> [RowFixture] {
    var rows: [RowFixture] = []
    var cursor = 0
    var templateCursor = 0
    while cursor < count {
        let template = templates[templateCursor % templates.count]
        let remaining = count - cursor
        let take = min(template.widths.count, remaining)
        rows.append(
            RowFixture(
                template: template,
                items: Array(covers[cursor..<(cursor + take)]),
                itemWidths: Array(template.widths.prefix(take)),
                sequence: rows.count + 1
            )
        )
        cursor += take
        templateCursor += 1
    }
    return rows
}

private func deterministicUnit(_ seed: Int) -> CGFloat {
    var value = UInt64(truncatingIfNeeded: seed) &+ 0x9E3779B97F4A7C15
    value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
    value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
    value ^= value >> 31
    return CGFloat(value & 0xFFFF) / CGFloat(0xFFFF)
}

private func rowMetrics(_ row: RowFixture, rule: ComparisonRule) -> (gaps: [CGFloat], heights: [CGFloat], height: CGFloat) {
    let gaps = (0..<max(0, row.items.count - 1)).map { gapIndex -> CGFloat in
        switch rule {
        case .current:
            let unit = deterministicUnit(row.sequence * 97 + gapIndex * 7919)
            return 10 * (0.65 + unit * 0.70) // 10 px baseline, ±0.35 candidate.
        case .revised:
            return 10
        }
    }
    let heights = zip(row.items, row.itemWidths).map { item, width in
        width * item.aspectRatio
    }
    return (gaps, heights, heights.max() ?? 0)
}

private func sheetHeight(for rows: [RowFixture]) -> Int {
    let headerHeight: CGFloat = 126
    let rowLabelHeight: CGFloat = 24
    let rowGap: CGFloat = 24
    let content = rows.reduce(CGFloat.zero) { partial, row in
        let current = rowMetrics(row, rule: .current).height
        let revised = rowMetrics(row, rule: .revised).height
        return partial + rowLabelHeight + max(current, revised) + rowGap
    }
    return Int(ceil(headerHeight + content + 32))
}

private func drawText(
    _ value: String,
    in rect: CGRect,
    size: CGFloat,
    weight: NSFont.Weight = .regular,
    color: NSColor = ink,
    alignment: NSTextAlignment = .left
) {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = alignment
    paragraph.lineBreakMode = .byTruncatingTail
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color,
        .paragraphStyle: paragraph,
    ]
    let canvasRect = CGRect(
        x: rect.minX,
        y: currentCanvasHeight - rect.maxY,
        width: rect.width,
        height: rect.height
    )
    NSString(string: value).draw(in: canvasRect, withAttributes: attributes)
}

private func drawDashedRule(from x1: CGFloat, to x2: CGFloat, y: CGFloat) {
    ruleInk.setStroke()
    let path = NSBezierPath()
    path.lineWidth = 1
    path.setLineDash([4, 4], count: 2, phase: 0)
    let canvasY = currentCanvasHeight - y
    path.move(to: CGPoint(x: x1, y: canvasY))
    path.line(to: CGPoint(x: x2, y: canvasY))
    path.stroke()
}

private func drawAnchorMark(x: CGFloat, y: CGFloat, width: CGFloat) {
    let marker = CGRect(x: x, y: y - 18, width: width, height: 16)
    let canvasMarker = CGRect(
        x: marker.minX,
        y: currentCanvasHeight - marker.maxY,
        width: marker.width,
        height: marker.height
    )
    ink.withAlphaComponent(0.88).setFill()
    NSBezierPath(roundedRect: canvasMarker, xRadius: 4, yRadius: 4).fill()
    drawText("M08 ✓", in: marker.insetBy(dx: 5, dy: 1), size: 9, weight: .medium, color: wallWhite)
}

private func drawRow(
    _ row: RowFixture,
    atX wallX: CGFloat,
    topY: CGFloat,
    wallWidth: CGFloat,
    rule: ComparisonRule,
    grayscale: Bool
) {
    let labelHeight: CGFloat = 24
    let metrics = rowMetrics(row, rule: rule)
    let itemTotal = row.itemWidths.reduce(0, +)
    let gapTotal = metrics.gaps.reduce(0, +)
    let groupWidth = itemTotal + gapTotal
    var x = wallX + (wallWidth - groupWidth) / 2
    let contentTop = topY + labelHeight

    drawText(
        "\(row.template.id) · ITEMS \(row.items.first!.id)–\(row.items.last!.id)",
        in: CGRect(x: wallX + 18, y: topY, width: 230, height: 18),
        size: 10,
        weight: .medium,
        color: mutedInk
    )
    drawText(
        "M03 · M04/S04 · X01",
        in: CGRect(x: wallX + wallWidth - 230, y: topY, width: 212, height: 18),
        size: 9,
        weight: .medium,
        color: mutedInk,
        alignment: .right
    )

    let alignmentY: CGFloat
    switch rule {
    case .current:
        alignmentY = contentTop
    case .revised:
        alignmentY = contentTop + metrics.height / 2
    }
    drawDashedRule(from: wallX + 18, to: wallX + wallWidth - 18, y: alignmentY)

    for itemIndex in row.items.indices {
        let item = row.items[itemIndex]
        let width = row.itemWidths[itemIndex]
        let height = metrics.heights[itemIndex]
        let y: CGFloat
        switch rule {
        case .current:
            y = contentTop + deterministicUnit(row.sequence * 313 + itemIndex * 17) * 10
        case .revised:
            y = contentTop + (metrics.height - height) / 2
        }
        let destination = CGRect(x: x, y: y, width: width, height: height)
        let canvasDestination = CGRect(
            x: destination.minX,
            y: currentCanvasHeight - destination.maxY,
            width: destination.width,
            height: destination.height
        )
        let image = grayscale ? item.grayscale : item.color
        NSGraphicsContext.current?.imageInterpolation = .high
        NSImage(cgImage: image, size: canvasDestination.size).draw(in: canvasDestination)
        if row.template.anchorIndex == itemIndex {
            drawAnchorMark(x: x, y: y, width: min(54, width))
        }
        if itemIndex < metrics.gaps.count {
            x += width + metrics.gaps[itemIndex]
        }
    }
}

private func renderComparison(count: Int, covers: [CoverCrop], grayscale: Bool) throws -> URL {
    let fixtures = rows(for: count, covers: covers)
    let width = 1800
    let height = sheetHeight(for: fixtures)
    let bitmap = makeBitmap(width: width, height: height)
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    currentCanvasHeight = CGFloat(height)
    wallWhite.setFill()
    NSBezierPath(rect: CGRect(x: 0, y: 0, width: width, height: height)).fill()

    let title = "HANGING LANGUAGE A/B · \(count) ITEMS · \(grayscale ? "GRAYSCALE" : "COLOR")"
    drawText(title, in: CGRect(x: 40, y: 28, width: 1720, height: 34), size: 25, weight: .bold)
    drawText(
        "CANVAS #FAF9F5 · SAME ITEM ORDER + SAME T1–T7 MEMBERS · DIFFERENCES ARE LABELLED TO §52 PRINCIPLES",
        in: CGRect(x: 40, y: 66, width: 1720, height: 20),
        size: 10,
        weight: .medium,
        color: mutedInk
    )

    let margin: CGFloat = 40
    let gutter: CGFloat = 80
    let wallWidth = (CGFloat(width) - margin * 2 - gutter) / 2
    let revisedX = margin + wallWidth + gutter
    drawText(ComparisonRule.current.rawValue, in: CGRect(x: margin, y: 98, width: wallWidth, height: 22), size: 13, weight: .semibold)
    drawText(ComparisonRule.revised.rawValue, in: CGRect(x: revisedX, y: 98, width: wallWidth, height: 22), size: 13, weight: .semibold)

    var topY: CGFloat = 126
    let rowLabelHeight: CGFloat = 24
    let rowGap: CGFloat = 24
    for row in fixtures {
        drawRow(row, atX: margin, topY: topY, wallWidth: wallWidth, rule: .current, grayscale: grayscale)
        drawRow(row, atX: revisedX, topY: topY, wallWidth: wallWidth, rule: .revised, grayscale: grayscale)
        let maxHeight = max(
            rowMetrics(row, rule: .current).height,
            rowMetrics(row, rule: .revised).height
        )
        topY += rowLabelHeight + maxHeight + rowGap
    }

    NSGraphicsContext.restoreGraphicsState()
    let data = bitmap.representation(using: .png, properties: [:])!
    let suffix = grayscale ? "grayscale" : "color"
    let destination = outputDirectory.appendingPathComponent("hanging-ab-\(count)-\(suffix).png")
    try data.write(to: destination)
    return destination
}

guard let sourceImage = NSImage(contentsOf: sourceURL),
      let sourceCG = sourceImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fputs("Missing source artifact: \(sourceURL.path)\n", stderr)
    exit(1)
}

try fileManager.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
private let covers = try cropCovers(from: sourceCG)
for count in [14, 30, 50] {
    for grayscale in [false, true] {
        let output = try renderComparison(count: count, covers: covers, grayscale: grayscale)
        print(output.path)
    }
}
