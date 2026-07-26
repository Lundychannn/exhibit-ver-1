import Foundation
import UIKit

enum PhotoLibraryAccessLevel: Sendable {
    case readWrite
    case addOnly
}

enum PhotoLibraryAuthorizationStatus: Equatable, Sendable {
    case notDetermined
    case full
    case limited
    case denied
}

struct PhotoAssetMetadata: Equatable, Identifiable, Sendable {
    let localIdentifier: String
    let creationDate: Date?
    let pixelWidth: Int?
    let pixelHeight: Int?

    var id: String { localIdentifier }

    var displayAspectRatio: Double? {
        guard let pixelWidth,
              let pixelHeight,
              pixelWidth > 0,
              pixelHeight > 0 else {
            return nil
        }
        return Double(pixelWidth) / Double(pixelHeight)
    }

    init(
        localIdentifier: String,
        creationDate: Date?,
        pixelWidth: Int? = nil,
        pixelHeight: Int? = nil
    ) {
        self.localIdentifier = localIdentifier
        self.creationDate = creationDate
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
    }
}

enum PhotoLibraryServiceError: LocalizedError, Equatable {
    case accessDenied
    case assetUnavailable(String)
    case imageDataUnavailable(String)
    case cannotPresentLimitedLibraryPicker
    case assetCreationFailed

    var errorDescription: String? {
        switch self {
        case .accessDenied:
            "沒有照片權限；仍可改用純手動建檔。"
        case let .assetUnavailable(identifier):
            "照片資產目前不可用：\(identifier)"
        case let .imageDataUnavailable(identifier):
            "無法取得照片原圖：\(identifier)"
        case .cannotPresentLimitedLibraryPicker:
            "目前無法開啟有限照片管理器。"
        case .assetCreationFailed:
            "照片已拍攝，但無法寫入系統相簿。"
        }
    }
}

@MainActor
protocol PhotoLibraryServing: AnyObject {
    func authorizationStatus(for accessLevel: PhotoLibraryAccessLevel) -> PhotoLibraryAuthorizationStatus
    func requestAuthorization(for accessLevel: PhotoLibraryAccessLevel) async -> PhotoLibraryAuthorizationStatus
    func metadata(for localIdentifiers: [String]) async -> [PhotoAssetMetadata]
    func assets(in creationDateInterval: DateInterval) async -> [PhotoAssetMetadata]
    func thumbnail(for localIdentifier: String, targetSize: CGSize) async -> UIImage?
    func originalImageData(for localIdentifier: String) async throws -> Data
    func isAssetAvailable(_ localIdentifier: String) async -> Bool
    func presentLimitedLibraryPicker() async throws
    func saveCapturedImage(_ image: UIImage) async throws -> PhotoAssetMetadata
}

extension PhotoLibraryServing {
    func assets(in creationDateInterval: DateInterval) async -> [PhotoAssetMetadata] {
        []
    }
}

struct PhotoReferenceInput: Equatable, Sendable {
    let localIdentifier: String
    let capturedAt: Date?
    let sortOrder: Int
    let lastAvailability: PhotoAvailabilityStatus
}

enum PhotoVisitDateResolver {
    static func modalDay(
        from dates: [Date?],
        calendar: Calendar = .current
    ) -> Date? {
        var counts: [Date: (count: Int, firstIndex: Int)] = [:]

        for (index, optionalDate) in dates.enumerated() {
            guard let date = optionalDate else { continue }
            let day = calendar.startOfDay(for: date)
            let existing = counts[day]
            counts[day] = (
                count: (existing?.count ?? 0) + 1,
                firstIndex: existing?.firstIndex ?? index
            )
        }

        return counts.max { lhs, rhs in
            if lhs.value.count != rhs.value.count {
                return lhs.value.count < rhs.value.count
            }
            return lhs.value.firstIndex > rhs.value.firstIndex
        }?.key
    }
}
