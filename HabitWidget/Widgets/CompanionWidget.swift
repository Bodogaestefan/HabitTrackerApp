import WidgetKit
import SwiftUI
import SwiftData

struct CompanionEntry: TimelineEntry {
    let date: Date
    let species: CompanionSpecies
    let mood: CompanionMood
    let name: String
    let colorScheme: CompanionColorScheme
}

struct CompanionProvider: TimelineProvider {
    func placeholder(in context: Context) -> CompanionEntry {
        CompanionEntry(date: Date(), species: .cat, mood: .content, name: "Buddy", colorScheme: .classic)
    }

    func getSnapshot(in context: Context, completion: @escaping (CompanionEntry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CompanionEntry>) -> Void) {
        let modelContext = ModelContext(SharedModelContainer.container)
        let habits = (try? modelContext.fetch(FetchDescriptor<Habit>())) ?? []

        let defaults = UserDefaults(suiteName: SharedModelContainer.appGroupID)
        let speciesRaw = defaults?.string(forKey: "companionSpecies") ?? CompanionSpecies.cat.rawValue
        let species = CompanionSpecies(rawValue: speciesRaw) ?? .cat
        let mood = CompanionMood.calculate(from: habits)
        let name = defaults?.string(forKey: "companionName") ?? ""
        let colorSchemeRaw = defaults?.string(forKey: "companionColorScheme") ?? CompanionColorScheme.classic.rawValue
        let colorScheme = CompanionColorScheme(rawValue: colorSchemeRaw) ?? .classic

        let entry = CompanionEntry(date: Date(), species: species, mood: mood, name: name, colorScheme: colorScheme)
        // Refresh every two hours, and at midnight so the mood starts fresh for the new day.
        let calendar = Calendar.current
        let inTwoHours = calendar.date(byAdding: .hour, value: 2, to: Date())!
        let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date()))!
        completion(Timeline(entries: [entry], policy: .after(min(inTwoHours, midnight))))
    }
}

struct CompanionWidgetView: View {
    var entry: CompanionEntry

    var body: some View {
        CompanionBadgeView(species: entry.species, mood: entry.mood, name: entry.name, colorScheme: entry.colorScheme, size: 110)
            .padding()
            .containerBackground(.fill.tertiary, for: .widget)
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
