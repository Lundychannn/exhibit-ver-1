import Foundation
import Vision

struct VisionTextRecognitionService: TextRecognitionServing {
    static let preferredRecognitionLanguages = [
        "zh-Hant",
        "zh-Hans",
        "en-US",
        "ja-JP",
        "ko-KR",
    ]

    func recognizeText(in imageData: Data) async throws -> [OCRTextBlock] {
        try await Task.detached(priority: .utility) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.automaticallyDetectsLanguage = true
            request.minimumTextHeight = 0.01

            let supportedLanguages = Set(try request.supportedRecognitionLanguages())
            let configuredLanguages = Self.preferredRecognitionLanguages.filter(
                supportedLanguages.contains
            )
            if !configuredLanguages.isEmpty {
                request.recognitionLanguages = configuredLanguages
            }

            let handler = VNImageRequestHandler(data: imageData, options: [:])
            try handler.perform([request])

            return (request.results ?? []).compactMap { observation in
                guard let candidate = observation.topCandidates(1).first else {
                    return nil
                }
                return OCRTextBlock(
                    text: candidate.string,
                    boundingBox: observation.boundingBox,
                    confidence: candidate.confidence
                )
            }
        }.value
    }
}
