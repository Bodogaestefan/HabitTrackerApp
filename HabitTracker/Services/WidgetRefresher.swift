import SwiftData
import WidgetKit

enum WidgetRefresher {
    /// Reloads every widget. Pass the context that was just changed: SwiftData only autosaves later,
    /// and widgets read the store from disk, so without saving first they redraw with the old data.
    static func reloadAll(after context: ModelContext? = nil) {
        if let context, context.hasChanges {
            do {
                try context.save()
            } catch {
                print("Couldn't save before refreshing widgets: \(error)")
            }
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}
