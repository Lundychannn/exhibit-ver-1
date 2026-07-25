import ExhibitionPosterAppIntegration
import Foundation
import SwiftData

struct ExhibitionCreationInput: Sendable {
    var title: String = ""
    var startDate: Date?
    var endDate: Date?
    var visitDate: Date?
    var status: ExhibitionStatus = .visited
    var rating: Int?
    var publicReview: String = ""
    var privateNote: String = ""
    var coverPhotoIdentifier: String?
    var generatedCoverSeed: Int?
    var venueName: String = ""
    var venueAddress: String?
    var venueCity: String?
    var tagNames: [String] = []
    var photos: [PhotoReferenceInput] = []
}

enum ExhibitionCreationError: LocalizedError, Equatable {
    case titleRequired
    case venueRequired
    case visitDateRequired
    case invalidDateRange
    case invalidRating

    var errorDescription: String? {
        switch self {
        case .titleRequired: "請填寫展名。"
        case .venueRequired: "請填寫場館。"
        case .visitDateRequired: "「看過」的展覽需要觀展日期。"
        case .invalidDateRange: "展覽結束日期不可早於開始日期。"
        case .invalidRating: "評分必須介於 1 到 5。"
        }
    }
}

@MainActor
struct ExhibitionCreationService {
    let context: ModelContext
    var now: () -> Date = { .now }
    var seedGenerator: () -> Int = { Int.random(in: 0...Int.max) }

    @discardableResult
    func save(
        _ input: ExhibitionCreationInput,
        ingestionState: IngestionState
    ) throws -> ExhibitionRecord {
        try validate(input, ingestionState: ingestionState)

        let timestamp = now()
        let title = RecordNormalization.displayText(input.title)
        let venue = try upsertVenue(
            name: input.venueName,
            address: input.venueAddress,
            city: input.venueCity,
            usedAt: timestamp
        )
        let tags = try upsertTags(input.tagNames)
        let photos = input.photos
            .sorted { $0.sortOrder < $1.sortOrder }
            .map {
                PhotoReferenceRecord(
                    localIdentifier: $0.localIdentifier,
                    capturedAt: $0.capturedAt,
                    sortOrder: $0.sortOrder,
                    lastAvailability: $0.lastAvailability
                )
            }
        let cover = ExhibitionCoverRecord(
            title: title.isEmpty ? "未命名展覽" : title,
            seed: input.generatedCoverSeed ?? seedGenerator(),
            paletteVersion: .current
        )
        let record = ExhibitionRecord(
            title: title,
            startDate: input.startDate,
            endDate: input.endDate,
            visitDate: input.visitDate,
            status: input.status,
            rating: input.rating,
            publicReview: input.publicReview.trimmingCharacters(in: .whitespacesAndNewlines),
            privateNote: input.privateNote.trimmingCharacters(in: .whitespacesAndNewlines),
            coverPhotoIdentifier: input.coverPhotoIdentifier,
            createdAt: timestamp,
            updatedAt: timestamp,
            ingestionState: ingestionState,
            venue: venue,
            photos: photos,
            tags: tags,
            generatedCover: cover
        )

        context.insert(record)
        for photo in photos {
            context.insert(photo)
        }
        try context.save()
        return record
    }

    private func validate(
        _ input: ExhibitionCreationInput,
        ingestionState: IngestionState
    ) throws {
        if let startDate = input.startDate,
           let endDate = input.endDate,
           endDate < startDate {
            throw ExhibitionCreationError.invalidDateRange
        }
        if let rating = input.rating, !(1...5).contains(rating) {
            throw ExhibitionCreationError.invalidRating
        }
        guard ingestionState == .complete else { return }
        guard !RecordNormalization.key(input.title).isEmpty else {
            throw ExhibitionCreationError.titleRequired
        }
        guard !RecordNormalization.key(input.venueName).isEmpty else {
            throw ExhibitionCreationError.venueRequired
        }
        if input.status == .visited, input.visitDate == nil {
            throw ExhibitionCreationError.visitDateRequired
        }
    }

    private func upsertVenue(
        name: String,
        address: String?,
        city: String?,
        usedAt: Date
    ) throws -> VenueRecord? {
        let displayName = RecordNormalization.displayText(name)
        let normalizedKey = RecordNormalization.key(displayName)
        guard !normalizedKey.isEmpty else { return nil }

        let descriptor = FetchDescriptor<VenueRecord>(
            predicate: #Predicate { $0.normalizedKey == normalizedKey }
        )
        let venue: VenueRecord
        if let existing = try context.fetch(descriptor).first {
            venue = existing
            if displayName != venue.canonicalName,
               !venue.aliases.contains(displayName) {
                venue.aliases.append(displayName)
            }
            if venue.address == nil {
                venue.address = normalizedOptional(address)
            }
            if venue.city == nil {
                venue.city = normalizedOptional(city)
            }
        } else {
            venue = VenueRecord(
                canonicalName: displayName,
                normalizedKey: normalizedKey,
                address: normalizedOptional(address),
                city: normalizedOptional(city)
            )
            context.insert(venue)
        }

        venue.usageCount += 1
        venue.lastUsedAt = usedAt
        return venue
    }

    private func upsertTags(_ names: [String]) throws -> [TagRecord] {
        var tags: [TagRecord] = []
        var seenKeys: Set<String> = []

        for name in names {
            let displayName = RecordNormalization.displayText(name)
            let normalizedKey = RecordNormalization.key(displayName)
            guard !normalizedKey.isEmpty, seenKeys.insert(normalizedKey).inserted else {
                continue
            }

            let descriptor = FetchDescriptor<TagRecord>(
                predicate: #Predicate { $0.normalizedKey == normalizedKey }
            )
            if let existing = try context.fetch(descriptor).first {
                tags.append(existing)
            } else {
                let tag = TagRecord(
                    displayName: displayName,
                    normalizedKey: normalizedKey
                )
                context.insert(tag)
                tags.append(tag)
            }
        }
        return tags
    }

    private func normalizedOptional(_ value: String?) -> String? {
        guard let value else { return nil }
        let normalized = RecordNormalization.displayText(value)
        return normalized.isEmpty ? nil : normalized
    }
}
