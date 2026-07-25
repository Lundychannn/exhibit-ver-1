#!/usr/bin/env swift

import Foundation
import Vision

struct PosterRecord: Codable {
    let id: String
    let category: String
    let file: String
}

struct OCRLine: Codable {
    let text: String
    let confidence: Float
    let x: Double
    let y: Double
    let width: Double
    let height: Double
    let orientation: String
}

struct OCRAnalysis: Codable {
    let id: String
    let lines: [OCRLine]
    let titleText: String?
    let titleCharacters: Int
    let titleWords: Int
    let titleLengthBucket: String
    let titleOrientation: String
    let titleAlignment: String
    let textCoverage: Double
    let horizontalLineCount: Int
    let verticalLineCount: Int
    let recognitionError: String?

    enum CodingKeys: String, CodingKey {
        case id, lines
        case titleText = "title_text"
        case titleCharacters = "title_characters"
        case titleWords = "title_words"
        case titleLengthBucket = "title_length_bucket"
        case titleOrientation = "title_orientation"
        case titleAlignment = "title_alignment"
        case textCoverage = "text_coverage"
        case horizontalLineCount = "horizontal_line_count"
        case verticalLineCount = "vertical_line_count"
        case recognitionError = "recognition_error"
    }
}

let recognitionLanguages: [String: [String]] = [
    "zh": ["zh-Hans", "zh-Hant", "en-US"],
    "ja": ["ja-JP", "en-US"],
    "ko": ["ko-KR", "en-US"],
    "th": ["th-TH", "en-US"],
    "en": ["en-US"],
    "es": ["es-ES", "en-US"],
    "ar": ["ar-SA", "en-US"],
    "sv": ["sv-SE", "en-US"],
    "no": ["nb-NO", "no-NO", "en-US"],
    "zh_en": ["zh-Hans", "zh-Hant", "en-US"],
    "ja_en": ["ja-JP", "en-US"],
]

func normalizedCharacterCount(_ value: String) -> Int {
    value.filter { !$0.isWhitespace && !$0.isPunctuation }.count
}

func analyze(_ record: PosterRecord, root: URL) -> OCRAnalysis {
    let imageURL = root.appendingPathComponent(record.file)
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    request.minimumTextHeight = 0.012
    request.recognitionLanguages = recognitionLanguages[record.category] ?? ["en-US"]

    do {
        let handler = VNImageRequestHandler(url: imageURL, options: [:])
        try handler.perform([request])
        let observations = request.results ?? []
        let lines: [OCRLine] = observations.compactMap { observation in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            let box = observation.boundingBox
            let characterCount = normalizedCharacterCount(candidate.string)
            let isVertical = characterCount >= 2 && box.height > box.width * 1.22
            return OCRLine(
                text: candidate.string,
                confidence: candidate.confidence,
                x: box.minX,
                y: box.minY,
                width: box.width,
                height: box.height,
                orientation: isVertical ? "vertical" : "horizontal"
            )
        }
        let plausibleTitleLines = lines.filter {
            normalizedCharacterCount($0.text) >= 2 && $0.confidence >= 0.15
        }
        let titleLine = plausibleTitleLines.max { lhs, rhs in
            // Font scale is the line height for horizontal text and width for vertical text.
            let lhsScale = lhs.orientation == "vertical" ? lhs.width : lhs.height
            let rhsScale = rhs.orientation == "vertical" ? rhs.width : rhs.height
            let lhsScore = lhsScale * (0.8 + min(lhs.width * lhs.height * 5, 0.8)) * Double(lhs.confidence)
            let rhsScore = rhsScale * (0.8 + min(rhs.width * rhs.height * 5, 0.8)) * Double(rhs.confidence)
            return lhsScore < rhsScore
        }
        let title = titleLine?.text
        let characterCount = title.map(normalizedCharacterCount) ?? 0
        let wordCount = title?.split(whereSeparator: { $0.isWhitespace }).count ?? 0
        let bucket: String
        switch characterCount {
        case 0: bucket = "unrecognized"
        case 1...5: bucket = "1-5"
        case 6...12: bucket = "6-12"
        case 13...20: bucket = "13-20"
        default: bucket = "21+"
        }
        let centerX = titleLine.map { $0.x + $0.width / 2 } ?? 0.5
        let alignment = centerX < 0.39 ? "leading" : centerX > 0.61 ? "trailing" : "center"
        return OCRAnalysis(
            id: record.id,
            lines: lines,
            titleText: title,
            titleCharacters: characterCount,
            titleWords: wordCount,
            titleLengthBucket: bucket,
            titleOrientation: titleLine?.orientation ?? "unrecognized",
            titleAlignment: alignment,
            textCoverage: min(1, lines.reduce(0) { $0 + $1.width * $1.height }),
            horizontalLineCount: lines.filter { $0.orientation == "horizontal" }.count,
            verticalLineCount: lines.filter { $0.orientation == "vertical" }.count,
            recognitionError: nil
        )
    } catch {
        return OCRAnalysis(
            id: record.id,
            lines: [],
            titleText: nil,
            titleCharacters: 0,
            titleWords: 0,
            titleLengthBucket: "unrecognized",
            titleOrientation: "unrecognized",
            titleAlignment: "center",
            textCoverage: 0,
            horizontalLineCount: 0,
            verticalLineCount: 0,
            recognitionError: String(describing: error)
        )
    }
}

guard CommandLine.arguments.count == 3 else {
    FileHandle.standardError.write(Data("usage: ocr_layout MANIFEST_JSON OUTPUT_JSON\n".utf8))
    exit(2)
}

let inputURL = URL(fileURLWithPath: CommandLine.arguments[1]).standardizedFileURL
let outputURL = URL(fileURLWithPath: CommandLine.arguments[2]).standardizedFileURL
let root = inputURL.deletingLastPathComponent().deletingLastPathComponent()
let decoder = JSONDecoder()
let records = try decoder.decode([PosterRecord].self, from: Data(contentsOf: inputURL))
var analyses: [OCRAnalysis] = []
for (index, record) in records.enumerated() {
    analyses.append(analyze(record, root: root))
    print("ocr \(index + 1)/\(records.count) \(record.id)")
}
let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
try encoder.encode(analyses).write(to: outputURL, options: .atomic)
