import Foundation
import SwiftData

enum SharedModelContainer {
    static let appGroupID = "group.com.bodo.HabitTracker"

    static let container: ModelContainer = {
        let schema = Schema([Habit.self, HabitLog.self])

        guard let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) else {
            fatalError("Could not find App Group container. Check the App Groups capability is enabled on both targets.")
        }

        let storeURL = groupURL.appendingPathComponent("HabitTracker.sqlite")
        let configuration = ModelConfiguration(schema: schema, url: storeURL)

        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Could not create shared ModelContainer: \(error)")
        }
    }()
}
