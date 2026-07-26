import Foundation
import SwiftData

enum ExhibitionDetailServiceError: LocalizedError, Equatable {
    case invalidRating
    case photoDoesNotBelongToExhibition

    var errorDescription: String? {
        switch self {
        case .invalidRating:
            "評分必須介於 1 到 5。"
        case .photoDoesNotBelongToExhibition:
            "這張照片不屬於目前展覽。"
        }
    }
}

struct PhotoSuggestionWindow: Equatable {
    let interval: DateInterval

    init?(
        visitDate: Date?,
        calendar: Calendar = .autoupdatingCurrent
    ) {
        guard let visitDate else { return nil }
        let visitDay = calendar.startOfDay(for: visitDate)
        guard let start = calendar.date(byAdding: .day, value: -1, to: visitDay),
              let end = calendar.date(byAdding: .day, value: 2, to: visitDay) else {
            return nil
        }
        interval = DateInterval(start: start, end: end)
    }

    func contains(_ date: Date?) -> Bool {
        guard let date else { return false }
        return date >= interval.start && date < interval.end
    }
}

@MainActor
struct ExhibitionDetailService {
    let context: ModelContext
    var now: () -> Date = { .now }

    func updateRating(
        _ rating: Int?,
        for exhibition: ExhibitionRecord
    ) throws {
        if let rating, !(1...5).contains(rating) {
            throw ExhibitionDetailServiceError.invalidRating
        }
        exhibition.rating = rating
        try touchAndSave(exhibition)
    }

    func updateNotes(
        publicReview: String,
        privateNote: String,
        for exhibition: ExhibitionRecord
    ) throws {
        exhibition.publicReview = publicReview
            .trimmingCharacters(in: .whitespacesAndNewlines)
        exhibition.privateNote = privateNote
            .trimmingCharacters(in: .whitespacesAndNewlines)
        try touchAndSave(exhibition)
    }

    func updateArtworkNote(
        _ note: String,
        for reference: PhotoReferenceRecord
    ) throws {
        reference.artworkNote = note
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let exhibition = reference.exhibition {
            exhibition.updatedAt = now()
        }
        try context.save()
    }

    func setCover(
        _ reference: PhotoReferenceRecord?,
        for exhibition: ExhibitionRecord
    ) throws {
        if let reference,
           reference.exhibition?.id != exhibition.id {
            throw ExhibitionDetailServiceError.photoDoesNotBelongToExhibition
        }
        exhibition.coverPhotoIdentifier = reference?.localIdentifier
        try touchAndSave(exhibition)
    }

    @discardableResult
    func addPhotoReferences(
        from metadata: [PhotoAssetMetadata],
        to exhibition: ExhibitionRecord
    ) throws -> [PhotoReferenceRecord] {
        let currentIdentifiers = Set(
            exhibition.photos.map(\.localIdentifier)
        )
        let globallyReferencedIdentifiers = Set(
            try context.fetch(FetchDescriptor<PhotoReferenceRecord>())
                .map(\.localIdentifier)
        )
        var seenIdentifiers = currentIdentifiers
        var nextSortOrder = (exhibition.photos.map(\.sortOrder).max() ?? -1) + 1
        var inserted: [PhotoReferenceRecord] = []

        for asset in metadata {
            guard seenIdentifiers.insert(asset.localIdentifier).inserted,
                  !globallyReferencedIdentifiers.contains(asset.localIdentifier) else {
                continue
            }
            let reference = PhotoReferenceRecord(
                localIdentifier: asset.localIdentifier,
                capturedAt: asset.creationDate,
                sortOrder: nextSortOrder,
                lastAvailability: .available,
                exhibition: exhibition
            )
            nextSortOrder += 1
            exhibition.photos.append(reference)
            context.insert(reference)
            inserted.append(reference)
        }

        guard !inserted.isEmpty else { return [] }
        try touchAndSave(exhibition)
        return inserted
    }

    func removePhotoReference(
        _ reference: PhotoReferenceRecord,
        from exhibition: ExhibitionRecord
    ) throws {
        guard reference.exhibition?.id == exhibition.id else {
            throw ExhibitionDetailServiceError.photoDoesNotBelongToExhibition
        }

        if exhibition.coverPhotoIdentifier == reference.localIdentifier {
            exhibition.coverPhotoIdentifier = nil
        }
        exhibition.photos.removeAll {
            $0.localIdentifier == reference.localIdentifier
        }
        context.delete(reference)
        try touchAndSave(exhibition)
    }

    private func touchAndSave(_ exhibition: ExhibitionRecord) throws {
        exhibition.updatedAt = now()
        try context.save()
    }
}
