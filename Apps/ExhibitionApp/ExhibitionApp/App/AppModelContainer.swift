import Foundation
import SwiftData

enum AppModelContainer {
    static let schema = Schema(versionedSchema: ExhibitionSchemaV1.self)

    static func make(
        inMemory: Bool = false,
        storeURL: URL? = nil
    ) throws -> ModelContainer {
        let configuration: ModelConfiguration

        if let storeURL {
            configuration = ModelConfiguration(
                "ExhibitionApp-v1",
                schema: schema,
                url: storeURL,
                cloudKitDatabase: .none
            )
        } else {
            configuration = ModelConfiguration(
                "ExhibitionApp-v1",
                schema: schema,
                isStoredInMemoryOnly: inMemory,
                cloudKitDatabase: .none
            )
        }

        return try ModelContainer(
            for: schema,
            migrationPlan: ExhibitionMigrationPlan.self,
            configurations: configuration
        )
    }
}
