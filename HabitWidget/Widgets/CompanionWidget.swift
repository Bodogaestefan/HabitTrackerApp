import WidgetKit
import SwiftUI
import SwiftData

struct CompanionEntry: TimelineEntry {
    let date: Date
    let mood: CompanionMood
    /// Nil until a companion has been created in the app.
    let name: String?
}

struct CompanionProvider: TimelineProvider {
    func placeholder(in context: Context) -> CompanionEntry {
        CompanionEntry(date: Date(), mood: .energetic, name: CompanionStore.name)
    }

    func getSnapshot(in context: Context, completion: @escaping (CompanionEntry) -> Void) {
        completion(currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CompanionEntry>) -> Void) {
        // Refresh every two hours, and at midnight so the mood starts fresh for the new day.
        let calendar = Calendar.current
        let inTwoHours = calendar.date(byAdding: .hour, value: 2, to: Date())!
        let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date()))!
        completion(Timeline(entries: [currentEntry()], policy: .after(min(inTwoHours, midnight))))
    }

    private func currentEntry() -> CompanionEntry {
        let modelContext = ModelContext(SharedModelContainer.container)
        let habits = (try? modelContext.fetch(FetchDescriptor<Habit>())) ?? []
        return CompanionEntry(date: Date(), mood: CompanionMood.calculate(from: habits), name: CompanionStore.name)
    }
}

struct CompanionWidgetView: View {
    var entry: CompanionEntry

    var body: some View {
        CompanionBadgeView(mood: entry.mood, name: entry.name, size: 100)
            .containerBackground(for: .widget) {
                LinearGradient(colors: entry.mood.skyColors, startPoint: .top, endPoint: .bottom)
            }
    }
}

struct CompanionWidget: Widget {
    let kind: String = "CompanionWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CompanionProvider()) { entry in
            CompanionWidgetView(entry: entry)
        }
        .configurationDisplayName("Habit Companion")
        .description("See how your companion is feeling based on today's habits.")
        .supportedFamilies([.systemSmall])
    }
}
