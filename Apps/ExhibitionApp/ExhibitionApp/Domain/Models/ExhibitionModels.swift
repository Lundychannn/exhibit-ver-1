import ExhibitionPosterAppIntegration
import Foundation
import SwiftData

enum ExhibitionStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case visited
    case wantToSee

    var id: Self { self }

    var displayName: String {
        switch self {
        case .visited: "看過"
        case .wantToSee: "想看"
        }
    }
}

enum IngestionState: String, Codable, CaseIterable, Identifiable, Sendable {
    case complete
    case needsReview

    var id: Self { self }

    var displayName: String {
        switch self {
        case .complete: "已完成"
        case .needsReview: "待整理"
        }
    }
}

enum PhotoAvailabilityStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case unknown
    case available
    case unavailable

    var id: Self { self }
}

@Model
final class ExhibitionRecord {
    @Attribute(.unique) var id: UUID
    var title: String
    var startDate: Date?
    var endDate: Date?
    var visitDate: Date?
    var statusRawValue: String

    var status: ExhibitionStatus {
        get { ExhibitionStatus(rawValue: statusRawValue) ?? .visited }
        set { statusRawValue = newValue.rawValue }
    }
    var rating: Int?
    var publicReview: String
    var privateNote: String
    var coverPhotoIdentifier: String?
    var createdAt: Date
    var updatedAt: Date
    var ingestionStateRawValue: String

    var ingestionState: IngestionState {
        get { IngestionState(rawValue: ingestionStateRawValue) ?? .needsReview }
        set { ingestionStateRawValue = newValue.rawValue }
    }

    @Relationship(deleteRule: .nullify, inverse: \VenueRecord.exhibitions)
    var venue: VenueRecord?

    @Relationship(deleteRule: .cascade, inverse: \PhotoReferenceRecord.exhibition)
    var photos: [PhotoReferenceRecord]

    @Relationship(deleteRule: .nullify, inverse: \TagRecord.exhibitions)
    var tags: [TagRecord]

    @Relationship(deleteRule: .cascade)
    var generatedCover: ExhibitionCoverRecord?

    init(
        id: UUID = UUID(),
        title: String,
        startDate: Date? = nil,
        endDate: Date? = nil,
        visitDate: Date? = nil,
        status: ExhibitionStatus,
        rating: Int? = nil,
        publicReview: String = "",
        privateNote: String = "",
        coverPhotoIdentifier: String? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now,
        ingestionState: IngestionState,
        venue: VenueRecord? = nil,
        photos: [PhotoReferenceRecord] = [],
        tags: [TagRecord] = [],
        generatedCover: ExhibitionCoverRecord? = nil
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.visitDate = visitDate
        self.statusRawValue = status.rawValue
        self.rating = rating
        self.publicReview = publicReview
        self.privateNote = privateNote
        self.coverPhotoIdentifier = coverPhotoIdentifier
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.ingestionStateRawValue = ingestionState.rawValue
        self.venue = venue
        self.photos = photos
        self.tags = tags
        self.generatedCover = generatedCover
    }
}

@Model
final class VenueRecord {
    var canonicalName: String
    @Attribute(.unique) var normalizedKey: String
    var aliases: [String]
    var address: String?
    var city: String?
    var usageCount: Int
    var lastUsedAt: Date?

    var exhibitions: [ExhibitionRecord]

    init(
        canonicalName: String,
        normalizedKey: String,
        aliases: [String] = [],
        address: String? = nil,
        city: String? = nil,
        usageCount: Int = 0,
        lastUsedAt: Date? = nil,
        exhibitions: [ExhibitionRecord] = []
    ) {
        self.canonicalName = canonicalName
        self.normalizedKey = normalizedKey
        self.aliases = aliases
        self.address = address
        self.city = city
        self.usageCount = usageCount
        self.lastUsedAt = lastUsedAt
        self.exhibitions = exhibitions
    }
}

@Model
final class PhotoReferenceRecord {
    @Attribute(.unique) var localIdentifier: String
    var capturedAt: Date?
    var sortOrder: Int
    var artworkNote: String
    var lastAvailabilityRawValue: String

    var lastAvailability: PhotoAvailabilityStatus {
        get { PhotoAvailabilityStatus(rawValue: lastAvailabilityRawValue) ?? .unknown }
        set { lastAvailabilityRawValue = newValue.rawValue }
    }

    var exhibition: ExhibitionRecord?

    init(
        localIdentifier: String,
        capturedAt: Date? = nil,
        sortOrder: Int = 0,
        artworkNote: String = "",
        lastAvailability: PhotoAvailabilityStatus = .unknown,
        exhibition: ExhibitionRecord? = nil
    ) {
        self.localIdentifier = localIdentifier
        self.capturedAt = capturedAt
        self.sortOrder = sortOrder
        self.artworkNote = artworkNote
        self.lastAvailabilityRawValue = lastAvailability.rawValue
        self.exhibition = exhibition
    }
}

@Model
final class TagRecord {
    var displayName: String
    @Attribute(.unique) var normalizedKey: String

    var exhibitions: [ExhibitionRecord]

    init(
        displayName: String,
        normalizedKey: String,
        exhibitions: [ExhibitionRecord] = []
    ) {
        self.displayName = displayName
        self.normalizedKey = normalizedKey
        self.exhibitions = exhibitions
    }
}

@Model
final class YearWallState {
    #Unique<YearWallState>([\.year, \.roomOrdinal])

    var year: Int
    var roomOrdinal: Int
    var wallSeed: Int

    init(year: Int, roomOrdinal: Int, wallSeed: Int = 0) {
        self.year = year
        self.roomOrdinal = roomOrdinal
        self.wallSeed = wallSeed
    }
}
