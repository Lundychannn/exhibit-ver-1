import Observation
import SwiftData
import UIKit

@MainActor
@Observable
final class ManualEntryAssistance {
    private(set) var ocrCandidates = OCRCandidateSet.empty
    private(set) var venueSuggestions: [VenueAutocompleteSuggestion] = []

    private let photoLibrary: any PhotoLibraryServing
    private let textRecognizer: any TextRecognitionServing
    private var ocrTask: Task<Void, Never>?
    private var selectedVenueKey: String?

    init(
        photoLibrary: any PhotoLibraryServing,
        textRecognizer: any TextRecognitionServing
    ) {
        self.photoLibrary = photoLibrary
        self.textRecognizer = textRecognizer
    }

    func recognizeAssets(_ localIdentifiers: [String]) {
        ocrTask?.cancel()
        ocrCandidates = .empty
        guard !localIdentifiers.isEmpty else { return }

        ocrTask = Task { [weak self] in
            guard let self else { return }
            var images: [Data] = []

            for identifier in localIdentifiers {
                guard !Task.isCancelled else { return }
                if let data = try? await photoLibrary.originalImageData(for: identifier) {
                    images.append(data)
                }
            }

            guard !Task.isCancelled else { return }
            let candidates = await OCRCandidatePipeline(recognizer: textRecognizer)
                .candidates(from: images)
            guard !Task.isCancelled else { return }
            ocrCandidates = candidates
        }
    }

    func recognizeCapturedImage(_ image: UIImage) {
        ocrTask?.cancel()
        ocrCandidates = .empty
        guard let data = image.jpegData(compressionQuality: 0.95) else { return }

        ocrTask = Task { [weak self] in
            guard let self else { return }
            let candidates = await OCRCandidatePipeline(recognizer: textRecognizer)
                .candidates(from: [data])
            guard !Task.isCancelled else { return }
            ocrCandidates = candidates
        }
    }

    func updateVenueSuggestions(
        for query: String,
        in context: ModelContext
    ) async {
        do {
            try await Task.sleep(for: .milliseconds(100))
        } catch {
            return
        }
        guard !Task.isCancelled else { return }

        let queryKey = RecordNormalization.key(query)
        guard !queryKey.isEmpty, queryKey != selectedVenueKey else {
            venueSuggestions = []
            return
        }
        venueSuggestions = (
            try? VenueAutocompleteService(context: context).suggestions(for: query)
        ) ?? []
    }

    func selectVenue(_ suggestion: VenueAutocompleteSuggestion) {
        selectedVenueKey = suggestion.normalizedKey
        venueSuggestions = []
    }

    func clearVenueSuggestions() {
        venueSuggestions = []
    }

    func cancel() {
        ocrTask?.cancel()
    }
}
