import SwiftUI
import SwiftData

@main
struct HabitTrackerApp: App {
    var sharedModelContainer: ModelContainer = SharedModelContainer.container

    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    init() {
        // Everyone starts with Sprout in their collection, so there's always a companion on the home screen.
        CompanionCollection.shared.setUp()
    }

    var body: some Scene {
        WindowGroup {
            ThemedRoot {
                ContentView()
                    .fullScreenCover(isPresented: Binding(get: { !hasCompletedOnboarding }, set: { _ in })) {
                        OnboardingView { hasCompletedOnboarding = true }
                    }
            }
        }
        .modelContainer(sharedModelContainer)
    }
}

/// Applies the user's accent and light/dark choice to everything, and updates the moment they change.
private struct ThemedRoot<Content: View>: View {
    @ViewBuilder let content: Content
    private let settings = AppSettings.shared

    var body: some View {
        content
            .tint(settings.accent.color)
            .preferredColorScheme(settings.appearance.colorScheme)
    }
}
