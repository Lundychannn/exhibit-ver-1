import ExhibitionPosterAppIntegration
import SwiftData

enum ExhibitionSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static let models: [any PersistentModel.Type] = [
        ExhibitionRecord.self,
        VenueRecord.self,
        PhotoReferenceRecord.self,
        TagRecord.self,
        YearWallState.self,
        ExhibitionCoverRecord.self,
    ]
}

enum ExhibitionMigrationPlan: SchemaMigrationPlan {
    static let schemas: [any VersionedSchema.Type] = [
        ExhibitionSchemaV1.self,
    ]

    static let stages: [MigrationStage] = []
}
