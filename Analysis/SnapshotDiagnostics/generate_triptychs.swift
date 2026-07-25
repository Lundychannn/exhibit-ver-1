import AppKit
import Foundation

struct PixelImage {
    let width: Int
    let height: Int
    let rgba: [UInt8]
}

struct BoundingBox: Codable {
    let minX: Int
    let minY: Int
    let maxX: Int
    let maxY: Int
}

struct RunMetric: Codable {
    let run: Int
    let maximumChannelDifference: Int
    let changedPixelCount: Int
    let changedPixelRatio: Double
    let boundingBox: BoundingBox?
    let edgeConcentrationRatio: Double
    let dominantRegion: String
}

struct SnapshotMetric: Codable {
    let name: String
    let width: Int
    let height: Int
    let representativeRun: Int
    let renderRunsPixelIdentical: Bool
    let runs: [RunMetric]
}

enum DiagnosticError: Error, CustomStringConvertible {
    case usage
    case unreadableImage(String)
    case mismatchedDimensions(String)

    var description: String {
        switch self {
        case .usage:
            return """
            Usage: generate_triptychs.swift GOLDEN_DIR RENDER_RUNS_DIR OUTPUT_DIR SNAPSHOT_NAME [...]
            RENDER_RUNS_DIR must contain render-run-1 through render-run-5.
            """
        case let .unreadableImage(path):
            return "Could not decode image at \(path)"
        case let .mismatchedDimensions(name):
            return "Golden and current dimensions differ for \(name)"
        }
    }
}

func loadPixelImage(at url: URL) throws -> PixelImage {
    guard
        let source = NSImage(contentsOf: url),
        let cgImage = source.cgImage(forProposedRect: nil, context: nil, hints: nil)
    else {
        throw DiagnosticError.unreadableImage(url.path)
    }

    let width = cgImage.width
    let height = cgImage.height
    var bytes = [UInt8](repeating: 0, count: width * height * 4)
    let rendered = bytes.withUnsafeMutableBytes { rawBuffer -> Bool in
        guard
            let baseAddress = rawBuffer.baseAddress,
            let context = CGContext(
                data: baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                    | CGBitmapInfo.byteOrder32Big.rawValue
            )
        else {
            return false
        }

        context.interpolationQuality = .none
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return true
    }

    guard rendered else {
        throw DiagnosticError.unreadableImage(url.path)
    }
    return PixelImage(width: width, height: height, rgba: bytes)
}

func luminance(_ image: PixelImage, x: Int, y: Int) -> Int {
    let index = (y * image.width + x) * 4
    let red = Int(image.rgba[index])
    let green = Int(image.rgba[index + 1])
    let blue = Int(image.rgba[index + 2])
    return (red * 299 + green * 587 + blue * 114) / 1_000
}

func dominantRegion(from counts: [Int]) -> String {
    let labels = [
        "top-left", "top-center", "top-right",
        "middle-left", "center", "middle-right",
        "bottom-left", "bottom-center", "bottom-right",
    ]
    guard let maximum = counts.enumerated().max(by: { $0.element < $1.element }) else {
        return "none"
    }
    return labels[maximum.offset]
}

func compare(golden: PixelImage, current: PixelImage, run: Int) throws -> RunMetric {
    guard golden.width == current.width, golden.height == current.height else {
        throw DiagnosticError.mismatchedDimensions("run \(run)")
    }

    var maximumDifference = 0
    var changedPixels = 0
    var edgePixels = 0
    var minX = golden.width
    var minY = golden.height
    var maxX = -1
    var maxY = -1
    var regionCounts = [Int](repeating: 0, count: 9)

    for y in 0 ..< golden.height {
        for x in 0 ..< golden.width {
            let index = (y * golden.width + x) * 4
            var pixelDifference = 0
            for channel in 0 ..< 4 {
                pixelDifference = max(
                    pixelDifference,
                    abs(Int(golden.rgba[index + channel]) - Int(current.rgba[index + channel]))
                )
            }
            guard pixelDifference > 0 else { continue }

            maximumDifference = max(maximumDifference, pixelDifference)
            changedPixels += 1
            minX = min(minX, x)
            minY = min(minY, y)
            maxX = max(maxX, x)
            maxY = max(maxY, y)

            let column = min(2, x * 3 / golden.width)
            let row = min(2, y * 3 / golden.height)
            regionCounts[row * 3 + column] += 1

            let left = luminance(golden, x: max(0, x - 1), y: y)
            let right = luminance(golden, x: min(golden.width - 1, x + 1), y: y)
            let above = luminance(golden, x: x, y: max(0, y - 1))
            let below = luminance(golden, x: x, y: min(golden.height - 1, y + 1))
            if max(abs(right - left), abs(below - above)) >= 12 {
                edgePixels += 1
            }
        }
    }

    let totalPixels = golden.width * golden.height
    let box = changedPixels == 0
        ? nil
        : BoundingBox(minX: minX, minY: minY, maxX: maxX, maxY: maxY)
    return RunMetric(
        run: run,
        maximumChannelDifference: maximumDifference,
        changedPixelCount: changedPixels,
        changedPixelRatio: Double(changedPixels) / Double(totalPixels),
        boundingBox: box,
        edgeConcentrationRatio: changedPixels == 0 ? 0 : Double(edgePixels) / Double(changedPixels),
        dominantRegion: dominantRegion(from: regionCounts)
    )
}

func makeHeatmap(golden: PixelImage, current: PixelImage) -> NSImage {
    var heatmap = [UInt8](repeating: 0, count: golden.width * golden.height * 4)
    for pixel in 0 ..< (golden.width * golden.height) {
        let index = pixel * 4
        var difference = 0
        for channel in 0 ..< 4 {
            difference = max(
                difference,
                abs(Int(golden.rgba[index + channel]) - Int(current.rgba[index + channel]))
            )
        }

        if difference == 0 {
            heatmap[index] = 14
            heatmap[index + 1] = 18
            heatmap[index + 2] = 24
        } else {
            heatmap[index] = UInt8(min(255, 48 + difference * 8))
            heatmap[index + 1] = UInt8(min(255, max(0, difference - 24) * 4))
            heatmap[index + 2] = 0
        }
        heatmap[index + 3] = 255
    }

    let image = NSImage(size: NSSize(width: golden.width, height: golden.height))
    image.lockFocus()
    if
        let context = NSGraphicsContext.current?.cgContext,
        let provider = CGDataProvider(data: Data(heatmap) as CFData),
        let cgImage = CGImage(
            width: golden.width,
            height: golden.height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: golden.width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(
                rawValue: CGImageAlphaInfo.premultipliedLast.rawValue
                    | CGBitmapInfo.byteOrder32Big.rawValue
            ),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    {
        context.interpolationQuality = .none
        context.draw(
            cgImage,
            in: CGRect(x: 0, y: 0, width: golden.width, height: golden.height)
        )
    }
    image.unlockFocus()
    return image
}

func writeTriptych(
    goldenURL: URL,
    currentURL: URL,
    golden: PixelImage,
    current: PixelImage,
    outputURL: URL,
    currentRun: Int
) throws {
    guard
        let goldenImage = NSImage(contentsOf: goldenURL),
        let currentImage = NSImage(contentsOf: currentURL)
    else {
        throw DiagnosticError.unreadableImage(currentURL.path)
    }

    let gap = 16
    let headerHeight = 44
    let panelWidth = golden.width
    let panelHeight = golden.height
    let canvasWidth = panelWidth * 3 + gap * 2
    let canvasHeight = panelHeight + headerHeight
    let canvas = NSImage(size: NSSize(width: canvasWidth, height: canvasHeight))
    let heatmap = makeHeatmap(golden: golden, current: current)
    let titles = ["Golden", "Current · run \(currentRun)", "Difference heatmap"]
    let images = [goldenImage, currentImage, heatmap]

    canvas.lockFocus()
    NSColor(calibratedWhite: 0.08, alpha: 1).setFill()
    NSRect(x: 0, y: 0, width: canvasWidth, height: canvasHeight).fill()
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 17, weight: .semibold),
        .foregroundColor: NSColor.white,
    ]

    for panel in 0 ..< 3 {
        let x = panel * (panelWidth + gap)
        let imageRect = NSRect(x: x, y: 0, width: panelWidth, height: panelHeight)
        images[panel].draw(in: imageRect)
        (titles[panel] as NSString).draw(
            at: NSPoint(x: x + 12, y: panelHeight + 11),
            withAttributes: attributes
        )
    }
    canvas.unlockFocus()

    guard
        let tiffData = canvas.tiffRepresentation,
        let bitmap = NSBitmapImageRep(data: tiffData),
        let pngData = bitmap.representation(using: .png, properties: [:])
    else {
        throw DiagnosticError.unreadableImage(outputURL.path)
    }
    try pngData.write(to: outputURL)
}

do {
    let arguments = Array(CommandLine.arguments.dropFirst())
    guard arguments.count >= 4 else { throw DiagnosticError.usage }
    let goldenDirectory = URL(fileURLWithPath: arguments[0], isDirectory: true)
    let renderRunsDirectory = URL(fileURLWithPath: arguments[1], isDirectory: true)
    let outputDirectory = URL(fileURLWithPath: arguments[2], isDirectory: true)
    let snapshotNames = Array(arguments.dropFirst(3))
    try FileManager.default.createDirectory(
        at: outputDirectory,
        withIntermediateDirectories: true
    )

    var allMetrics: [SnapshotMetric] = []
    var csv = """
    snapshot,run,max_channel_difference,changed_pixels,changed_pixel_ratio,edge_concentration_ratio,bounding_box,dominant_region,representative,render_runs_pixel_identical

    """

    for name in snapshotNames {
        let goldenURL = goldenDirectory.appendingPathComponent("\(name).png")
        let golden = try loadPixelImage(at: goldenURL)
        var currentImages: [PixelImage] = []
        var runMetrics: [RunMetric] = []

        for run in 1 ... 5 {
            let currentURL = renderRunsDirectory
                .appendingPathComponent("render-run-\(run)", isDirectory: true)
                .appendingPathComponent("\(name).png")
            let current = try loadPixelImage(at: currentURL)
            currentImages.append(current)
            runMetrics.append(try compare(golden: golden, current: current, run: run))
        }

        let sorted = runMetrics.sorted {
            if $0.changedPixelRatio == $1.changedPixelRatio {
                return $0.run < $1.run
            }
            return $0.changedPixelRatio < $1.changedPixelRatio
        }
        let representativeRun = sorted[sorted.count / 2].run
        let renderRunsIdentical = currentImages.dropFirst().allSatisfy {
            $0.width == currentImages[0].width
                && $0.height == currentImages[0].height
                && $0.rgba == currentImages[0].rgba
        }
        let metric = SnapshotMetric(
            name: name,
            width: golden.width,
            height: golden.height,
            representativeRun: representativeRun,
            renderRunsPixelIdentical: renderRunsIdentical,
            runs: runMetrics
        )
        allMetrics.append(metric)

        let currentURL = renderRunsDirectory
            .appendingPathComponent("render-run-\(representativeRun)", isDirectory: true)
            .appendingPathComponent("\(name).png")
        try writeTriptych(
            goldenURL: goldenURL,
            currentURL: currentURL,
            golden: golden,
            current: currentImages[representativeRun - 1],
            outputURL: outputDirectory.appendingPathComponent("\(name)-triptych.png"),
            currentRun: representativeRun
        )

        for runMetric in runMetrics {
            let box = runMetric.boundingBox.map {
                "\($0.minX):\($0.minY)-\($0.maxX):\($0.maxY)"
            } ?? "none"
            csv += [
                name,
                String(runMetric.run),
                String(runMetric.maximumChannelDifference),
                String(runMetric.changedPixelCount),
                String(format: "%.8f", runMetric.changedPixelRatio),
                String(format: "%.8f", runMetric.edgeConcentrationRatio),
                box,
                runMetric.dominantRegion,
                runMetric.run == representativeRun ? "yes" : "no",
                renderRunsIdentical ? "yes" : "no",
            ].joined(separator: ",") + "\n"
        }
    }

    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try encoder.encode(allMetrics).write(
        to: outputDirectory.appendingPathComponent("metrics.json")
    )
    try csv.write(
        to: outputDirectory.appendingPathComponent("metrics.csv"),
        atomically: true,
        encoding: .utf8
    )
} catch {
    fputs("\(error)\n", stderr)
    exit(1)
}
