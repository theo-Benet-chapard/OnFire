import SwiftUI
import SwiftData

@main struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            PageChargement()
        }.modelContainer(for: VilleFavorite.self)
    }
}
