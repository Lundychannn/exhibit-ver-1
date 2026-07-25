import Foundation

enum OCRCandidateExtractor {
    private struct RankedBlock {
        let index: Int
        let text: String
        let score: CGFloat
        let isVenueLike: Bool
    }

    private static let venueMarkers = [
        "museum", "gallery", "art center", "arts centre", "foundation",
        "美術館", "美术馆", "博物館", "博物馆", "畫廊", "画廊",
        "藝術中心", "艺术中心", "文化中心", "空間", "空间",
        "ギャラリー", "アートセンター",
        "미술관", "박물관", "갤러리", "아트센터",
    ]

    static func extract(
        from blocks: [OCRTextBlock],
        limit: Int = 5
    ) -> OCRCandidateSet {
        guard limit > 0 else { return .empty }

        let ranked = blocks.enumerated().compactMap { index, block -> RankedBlock? in
            let text = clean(block.text)
            guard !text.isEmpty else { return nil }

            let area = block.boundingBox.width * block.boundingBox.height
            let score = area * 6
                + block.boundingBox.maxY * 0.85
                + CGFloat(block.confidence) * 0.15
            let normalizedText = RecordNormalization.key(text)
            let isVenueLike = venueMarkers.contains {
                normalizedText.contains(RecordNormalization.key($0))
            }
            return RankedBlock(
                index: index,
                text: text,
                score: score,
                isVenueLike: isVenueLike
            )
        }

        let title = uniqueTexts(
            ranked.sorted(by: titleOrder),
            limit: limit
        )
        let venue = uniqueTexts(
            ranked.sorted(by: venueOrder),
            limit: limit
        )
        return OCRCandidateSet(title: title, venue: venue)
    }

    private static func titleOrder(_ lhs: RankedBlock, _ rhs: RankedBlock) -> Bool {
        if lhs.score != rhs.score {
            return lhs.score > rhs.score
        }
        return lhs.index < rhs.index
    }

    private static func venueOrder(_ lhs: RankedBlock, _ rhs: RankedBlock) -> Bool {
        if lhs.isVenueLike != rhs.isVenueLike {
            return lhs.isVenueLike
        }
        return titleOrder(lhs, rhs)
    }

    private static func uniqueTexts(
        _ blocks: [RankedBlock],
        limit: Int
    ) -> [String] {
        var seen: Set<String> = []
        var output: [String] = []

        for block in blocks {
            let key = RecordNormalization.key(block.text)
            guard !key.isEmpty, seen.insert(key).inserted else { continue }
            output.append(block.text)
            if output.count == limit {
                break
            }
        }
        return output
    }

    private static func clean(_ text: String) -> String {
        text
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
