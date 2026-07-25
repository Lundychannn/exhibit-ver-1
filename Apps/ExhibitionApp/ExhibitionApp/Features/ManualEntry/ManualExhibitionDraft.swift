import Foundation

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
    var photos: [PhotoReferenceInput] = []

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
            generatedCoverSeed: generatedCoverSeed,
            venueName: venueName,
            venueAddress: venueAddress,
            venueCity: venueCity,
            tagNames: tagsText.split(separator: ",").map(String.init),
            photos: photos
        )
    }
}
