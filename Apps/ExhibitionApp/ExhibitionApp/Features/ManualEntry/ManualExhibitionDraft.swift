import Foundation
import ExhibitionPosterLayout

enum ManualEntrySuggestionField {
    case title
    case venue
}

struct ManualExhibitionDraft {
    var title = ""
    var venueName = ""
    var venueCity = ""
    var venueAddress = ""
    var status: ExhibitionStatus = .visited
    var hasStartDate = false
    var startDate = Date.now
    var hasEndDate = false
    var endDate = Date.now
    var hasVisitDate = true
    var visitDate = Date.now
    var rating = 0
    var publicReview = ""
    var privateNote = ""
    var tagsText = ""
    var generatedCoverSeed = Int.random(in: 0...Int.max)
    var coverPhotoIdentifier: String?
    var photos: [PhotoReferenceInput] = []

    init() {}

    @MainActor
    init(record: ExhibitionRecord) {
        let fallbackDate = record.visitDate
            ?? record.startDate
            ?? record.endDate
            ?? .now

        title = record.title
        venueName = record.venue?.canonicalName ?? ""
        venueCity = record.venue?.city ?? ""
        venueAddress = record.venue?.address ?? ""
        status = record.status
        hasStartDate = record.startDate != nil
        startDate = record.startDate ?? fallbackDate
        hasEndDate = record.endDate != nil
        endDate = record.endDate ?? fallbackDate
        hasVisitDate = record.visitDate != nil
        visitDate = record.visitDate ?? fallbackDate
        rating = record.rating ?? 0
        publicReview = record.publicReview
        privateNote = record.privateNote
        tagsText = record.tags
            .sorted {
                $0.displayName.localizedStandardCompare($1.displayName)
                    == .orderedAscending
            }
            .map(\.displayName)
            .joined(separator: ", ")
        generatedCoverSeed = record.generatedCover?.seed
            ?? Int.random(in: 0...Int.max)
        coverPhotoIdentifier = record.coverPhotoIdentifier
        photos = record.photos.map {
            PhotoReferenceInput(
                localIdentifier: $0.localIdentifier,
                capturedAt: $0.capturedAt,
                sortOrder: $0.sortOrder,
                lastAvailability: $0.lastAvailability
            )
        }
    }

    mutating func applySuggestion(
        _ text: String,
        to field: ManualEntrySuggestionField
    ) {
        switch field {
        case .title:
            title = text
        case .venue:
            venueName = text
        }
    }

    mutating func replacePhotos(
        with metadata: [PhotoAssetMetadata],
        availability: PhotoAvailabilityStatus
    ) {
        photos = metadata.enumerated().map { index, asset in
            PhotoReferenceInput(
                localIdentifier: asset.localIdentifier,
                capturedAt: asset.creationDate,
                sortOrder: index,
                lastAvailability: availability
            )
        }

        if let modalDay = PhotoVisitDateResolver.modalDay(
            from: metadata.map(\.creationDate)
        ) {
            visitDate = modalDay
            hasVisitDate = true
        } else {
            hasVisitDate = false
        }
    }

    mutating func applyPastedCover(_ material: PastedCoverMaterial) {
        coverPhotoIdentifier = material.coverPhotoIdentifier
        let nextSortOrder = (photos.map(\.sortOrder).max() ?? -1) + 1
        let pastedReference = PhotoReferenceInput(
            localIdentifier: material.reference.localIdentifier,
            capturedAt: material.reference.capturedAt,
            sortOrder: photos.isEmpty ? 0 : nextSortOrder,
            lastAvailability: material.reference.lastAvailability
        )

        if let existingIndex = photos.firstIndex(
            where: { $0.localIdentifier == pastedReference.localIdentifier }
        ) {
            let existing = photos[existingIndex]
            photos[existingIndex] = PhotoReferenceInput(
                localIdentifier: existing.localIdentifier,
                capturedAt: existing.capturedAt ?? pastedReference.capturedAt,
                sortOrder: existing.sortOrder,
                lastAvailability: pastedReference.lastAvailability
            )
        } else {
            photos.append(pastedReference)
        }
    }

    mutating func applyAvailabilityUpdates(
        _ updates: [String: PhotoAvailabilityStatus]
    ) {
        photos = photos.map { photo in
            guard let availability = updates[photo.localIdentifier],
                  availability != photo.lastAvailability else {
                return photo
            }
            return PhotoReferenceInput(
                localIdentifier: photo.localIdentifier,
                capturedAt: photo.capturedAt,
                sortOrder: photo.sortOrder,
                lastAvailability: availability
            )
        }
    }

    mutating func rerollGeneratedCover(
        using generator: () -> Int = { Int.random(in: 0...Int.max) }
    ) {
        let previousSeed = generatedCoverSeed
        let proposedSeed = generator()
        generatedCoverSeed = proposedSeed == previousSeed
            ? (previousSeed == .max ? 0 : previousSeed + 1)
            : proposedSeed
    }

    var coverResolutionInput: CoverResolutionInput {
        CoverResolutionInput(
            specifiedPhotoIdentifier: coverPhotoIdentifier,
            photos: photos.map {
                CoverPhotoCandidate(
                    localIdentifier: $0.localIdentifier,
                    sortOrder: $0.sortOrder
                )
            },
            generatedCover: GeneratedCoverDescriptor(
                title: title,
                seed: generatedCoverSeed,
                paletteVersion: .current
            )
        )
    }

    var creationInput: ExhibitionCreationInput {
        ExhibitionCreationInput(
            title: title,
            startDate: hasStartDate ? startDate : nil,
            endDate: hasEndDate ? endDate : nil,
            visitDate: hasVisitDate ? visitDate : nil,
            status: status,
            rating: rating == 0 ? nil : rating,
            publicReview: publicReview,
            privateNote: privateNote,
            coverPhotoIdentifier: coverPhotoIdentifier,
            generatedCoverSeed: generatedCoverSeed,
            venueName: venueName,
            venueAddress: venueAddress,
            venueCity: venueCity,
            tagNames: tagsText.split(separator: ",").map(String.init),
            photos: photos
        )
    }
}
