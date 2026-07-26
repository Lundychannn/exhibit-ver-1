import ExhibitionPosterAppIntegration
import Foundation
import SwiftData

enum ExhibitionExportFormat: String, CaseIterable, Identifiable {
    case json
    case csv

    var id: Self { self }

    var displayName: String {
        rawValue.uppercased()
    }

    var fileExtension: String {
        rawValue
    }
}

struct ExhibitionExportArchive: Codable, Equatable {
    let formatVersion: Int
    let exportedAt: Date
    let exhibitions: [ExhibitionExportRecord]
    let venues: [VenueExportRecord]
    let tags: [TagExportRecord]
    let photoReferences: [PhotoReferenceExportRecord]
    let yearWallStates: [YearWallStateExportRecord]
}

struct ExhibitionExportRecord: Codable, Equatable {
    let id: UUID
    let title: String
    let startDate: Date?
    let endDate: Date?
    let visitDate: Date?
    let status: ExhibitionStatus
    let rating: Int?
    let publicReview: String
    let privateNote: String
    let coverPhotoIdentifier: String?
    let createdAt: Date
    let updatedAt: Date
    let ingestionState: IngestionState
    let venueNormalizedKey: String?
    let tagNormalizedKeys: [String]
    let photoLocalIdentifiers: [String]
    let generatedCover: GeneratedCoverExportDescriptor?
}

struct VenueExportRecord: Codable, Equatable {
    let canonicalName: String
    let normalizedKey: String
    let aliases: [String]
    let address: String?
    let city: String?
    let usageCount: Int
    let lastUsedAt: Date?
    let exhibitionIDs: [UUID]
}

struct TagExportRecord: Codable, Equatable {
    let displayName: String
    let normalizedKey: String
    let exhibitionIDs: [UUID]
}

struct PhotoReferenceExportRecord: Codable, Equatable {
    let localIdentifier: String
    let capturedAt: Date?
    let sortOrder: Int
    let artworkNote: String
    let lastAvailability: PhotoAvailabilityStatus
    let exhibitionID: UUID?
}

struct GeneratedCoverExportDescriptor: Codable, Equatable {
    let title: String
    let seed: Int
    let paletteVersion: String
}

struct YearWallStateExportRecord: Codable, Equatable {
    let year: Int
    let roomOrdinal: Int
    let wallSeed: Int
}

@MainActor
struct ExhibitionExportService {
    static let currentFormatVersion = 1

    let context: ModelContext
    var now: () -> Date = { .now }
    var fileManager: FileManager = .default

    func makeArchive(exportedAt: Date? = nil) throws -> ExhibitionExportArchive {
        let records = try context.fetch(FetchDescriptor<ExhibitionRecord>())
            .sorted(by: exhibitionOrder)
        let venues = try context.fetch(FetchDescriptor<VenueRecord>())
            .sorted { $0.normalizedKey < $1.normalizedKey }
        let tags = try context.fetch(FetchDescriptor<TagRecord>())
            .sorted { $0.normalizedKey < $1.normalizedKey }
        let photos = try context.fetch(FetchDescriptor<PhotoReferenceRecord>())
            .sorted(by: photoReferenceOrder)
        let wallStates = try context.fetch(FetchDescriptor<YearWallState>())
            .sorted {
                if $0.year != $1.year {
                    return $0.year < $1.year
                }
                return $0.roomOrdinal < $1.roomOrdinal
            }

        return ExhibitionExportArchive(
            formatVersion: Self.currentFormatVersion,
            exportedAt: exportedAt ?? now(),
            exhibitions: records.map(exportRecord),
            venues: venues.map(venueExportRecord),
            tags: tags.map(tagExportRecord),
            photoReferences: photos.map(photoExportRecord),
            yearWallStates: wallStates.map {
                YearWallStateExportRecord(
                    year: $0.year,
                    roomOrdinal: $0.roomOrdinal,
                    wallSeed: $0.wallSeed
                )
            }
        )
    }

    func jsonData(exportedAt: Date? = nil) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(makeArchive(exportedAt: exportedAt))
    }

    func csvString() throws -> String {
        let records = try context.fetch(FetchDescriptor<ExhibitionRecord>())
            .sorted(by: exhibitionOrder)
        let headers = [
            "id",
            "title",
            "venue",
            "startDate",
            "endDate",
            "visitDate",
            "status",
            "ingestionState",
            "rating",
            "publicReview",
            "privateNote",
            "photoCount",
        ]
        let rows = records.map { record in
            [
                record.id.uuidString,
                record.title,
                record.venue?.canonicalName ?? "",
                iso8601(record.startDate),
                iso8601(record.endDate),
                iso8601(record.visitDate),
                record.status.rawValue,
                record.ingestionState.rawValue,
                record.rating.map(String.init) ?? "",
                record.publicReview,
                record.privateNote,
                String(record.photos.count),
            ]
        }

        return ([headers] + rows)
            .map { $0.map(csvField).joined(separator: ",") }
            .joined(separator: "\r\n")
            + "\r\n"
    }

    func write(
        format: ExhibitionExportFormat,
        to directory: URL? = nil
    ) throws -> URL {
        let exportedAt = now()
        let directory = directory
            ?? fileManager.temporaryDirectory
                .appending(path: "ExhibitionAppExports", directoryHint: .isDirectory)
        try fileManager.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        let filename = "exhibition-export-\(fileTimestamp(exportedAt)).\(format.fileExtension)"
        let fileURL = directory.appending(path: filename)
        let data: Data

        switch format {
        case .json:
            data = try jsonData(exportedAt: exportedAt)
        case .csv:
            data = Data(try csvString().utf8)
        }

        try data.write(to: fileURL, options: .atomic)
        return fileURL
    }

    private func exportRecord(
        _ record: ExhibitionRecord
    ) -> ExhibitionExportRecord {
        ExhibitionExportRecord(
            id: record.id,
            title: record.title,
            startDate: record.startDate,
            endDate: record.endDate,
            visitDate: record.visitDate,
            status: record.status,
            rating: record.rating,
            publicReview: record.publicReview,
            privateNote: record.privateNote,
            coverPhotoIdentifier: record.coverPhotoIdentifier,
            createdAt: record.createdAt,
            updatedAt: record.updatedAt,
            ingestionState: record.ingestionState,
            venueNormalizedKey: record.venue?.normalizedKey,
            tagNormalizedKeys: record.tags.map(\.normalizedKey).sorted(),
            photoLocalIdentifiers: record.photos
                .sorted(by: photoReferenceOrder)
                .map(\.localIdentifier),
            generatedCover: record.generatedCover.map {
                GeneratedCoverExportDescriptor(
                    title: $0.title,
                    seed: $0.seed,
                    paletteVersion: $0.paletteVersion.rawValue
                )
            }
        )
    }

    private func venueExportRecord(_ venue: VenueRecord) -> VenueExportRecord {
        VenueExportRecord(
            canonicalName: venue.canonicalName,
            normalizedKey: venue.normalizedKey,
            aliases: venue.aliases.sorted(),
            address: venue.address,
            city: venue.city,
            usageCount: venue.usageCount,
            lastUsedAt: venue.lastUsedAt,
            exhibitionIDs: venue.exhibitions.map(\.id)
                .sorted { $0.uuidString < $1.uuidString }
        )
    }

    private func tagExportRecord(_ tag: TagRecord) -> TagExportRecord {
        TagExportRecord(
            displayName: tag.displayName,
            normalizedKey: tag.normalizedKey,
            exhibitionIDs: tag.exhibitions.map(\.id)
                .sorted { $0.uuidString < $1.uuidString }
        )
    }

    private func photoExportRecord(
        _ photo: PhotoReferenceRecord
    ) -> PhotoReferenceExportRecord {
        PhotoReferenceExportRecord(
            localIdentifier: photo.localIdentifier,
            capturedAt: photo.capturedAt,
            sortOrder: photo.sortOrder,
            artworkNote: photo.artworkNote,
            lastAvailability: photo.lastAvailability,
            exhibitionID: photo.exhibition?.id
        )
    }

    private func exhibitionOrder(
        _ lhs: ExhibitionRecord,
        _ rhs: ExhibitionRecord
    ) -> Bool {
        if lhs.createdAt != rhs.createdAt {
            return lhs.createdAt < rhs.createdAt
        }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    private func photoReferenceOrder(
        _ lhs: PhotoReferenceRecord,
        _ rhs: PhotoReferenceRecord
    ) -> Bool {
        let leftExhibitionID = lhs.exhibition?.id.uuidString ?? ""
        let rightExhibitionID = rhs.exhibition?.id.uuidString ?? ""
        if leftExhibitionID != rightExhibitionID {
            return leftExhibitionID < rightExhibitionID
        }
        if lhs.sortOrder != rhs.sortOrder {
            return lhs.sortOrder < rhs.sortOrder
        }
        return lhs.localIdentifier < rhs.localIdentifier
    }

    private func iso8601(_ date: Date?) -> String {
        guard let date else { return "" }
        return date.ISO8601Format()
    }

    private func csvField(_ value: String) -> String {
        guard value.contains(where: { character in
            character == "," || character == "\"" || character == "\n" || character == "\r"
        }) else {
            return value
        }
        return "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
    }

    private func fileTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        return formatter.string(from: date)
    }
}
