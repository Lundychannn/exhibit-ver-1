import CoreGraphics
import Foundation

struct OCRTextBlock: Equatable, Sendable {
    let text: String
    let boundingBox: CGRect
    let confidence: Float
}

protocol TextRecognitionServing: Sendable {
    func recognizeText(in imageData: Data) async throws -> [OCRTextBlock]
}

struct OCRCandidateSet: Equatable, Sendable {
    var title: [String]
    var venue: [String]

    static let empty = OCRCandidateSet(title: [], venue: [])
}

struct OCRCandidatePipeline: Sendable {
    let recognizer: any TextRecognitionServing
    var candidateLimit = 5

    func candidates(from images: [Data]) async -> OCRCandidateSet {
        var blocks: [OCRTextBlock] = []

        for imageData in images {
            guard !Task.isCancelled else { return .empty }
            do {
                blocks.append(contentsOf: try await recognizer.recognizeText(in: imageData))
            } catch is CancellationError {
                return .empty
            } catch {
                continue
            }
        }

        guard !Task.isCancelled else { return .empty }
        return OCRCandidateExtractor.extract(from: blocks, limit: candidateLimit)
    }
}
