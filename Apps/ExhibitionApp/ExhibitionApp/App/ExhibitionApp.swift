import SwiftData
import SwiftUI

@main
struct ExhibitionApp: App {
    private let modelContainer: ModelContainer

    init() {
        do {
            modelContainer = try AppModelContainer.make()
        } catch {
            fatalError("Unable to start ExhibitionApp ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            AppShell()
        }
        .modelContainer(modelContainer)
    }
}
