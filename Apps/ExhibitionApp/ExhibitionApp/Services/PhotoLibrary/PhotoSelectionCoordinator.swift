import Foundation
import SwiftData

enum PhotoSelectionResolution: Equatable {
    case ready([PhotoAssetMetadata])
    case denied
    case needsLimitedLibraryExpansion(missingIdentifiers: [String])
    case unavailable(missingIdentifiers: [String])
}

@MainActor
struct PhotoSelectionCoordinator {
    let photoLibrary: any PhotoLibraryServing

    func resolve(localIdentifiers: [String]) async -> PhotoSelectionResolution {
        let identifiers = unique(localIdentifiers)
        guard !identifiers.isEmpty else { return .ready([]) }

        let authorization = await photoLibrary.requestAuthorization(for: .readWrite)
        guard authorization != .denied,
              authorization != .notDetermined else {
            return .denied
        }

        let metadata = await photoLibrary.metadata(for: identifiers)
        let availableIdentifiers = Set(metadata.map(\.localIdentifier))
        let missing = identifiers.filter { !availableIdentifiers.contains($0) }
        guard !missing.isEmpty else { return .ready(metadata) }

        if authorization == .limited {
            return .needsLimitedLibraryExpansion(missingIdentifiers: missing)
        }
        return .unavailable(missingIdentifiers: missing)
    }

    private func unique(_ identifiers: [String]) -> [String] {
        var seen: Set<String> = []
        return identifiers.filter { seen.insert($0).inserted }
    }
}

@MainActor
enum PhotoReferenceAvailabilityUpdater {
    @discardableResult
    static func refresh(
        _ reference: PhotoReferenceRecord,
        using photoLibrary: any PhotoLibraryServing,
        in context: ModelContext
    ) async throws -> Bool {
        let isAvailable = await photoLibrary.isAssetAvailable(reference.localIdentifier)
        reference.lastAvailability = isAvailable ? .available : .unavailable
        try context.save()
        return isAvailable
    }
}
