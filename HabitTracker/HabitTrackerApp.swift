import SwiftUI
import SwiftData

@main
struct HabitTrackerApp: App {
    var sharedModelContainer: ModelContainer = SharedModelContainer.container

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onAppear { NotificationManager.requestAuthorizationIfNeeded() }
        }
        .modelContainer(sharedModelContainer)
    }
}
