import SwiftUI
import SwiftData

@main
struct AuraPlayerApp: App {
    let modelContainer: ModelContainer

    init() {
        do {
            let schema = Schema([AudioTrack.self, AudioPlaylist.self])
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            modelContainer = try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Failed to initialize SwiftData ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
        .modelContainer(modelContainer)
    }
}
