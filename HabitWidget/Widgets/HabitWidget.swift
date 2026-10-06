import WidgetKit
import SwiftUI
import SwiftData

struct HabitEntry: TimelineEntry {
    let date: Date
    /// Today's habits: still to do first, then done, then the ones not scheduled today.
    let habits: [HabitSnapshot]

    var dueToday: [HabitSnapshot] { habits.filter(\.isScheduledToday) }
    var doneCount: Int { dueToday.filter(\.isDone).count }
    var progress: Double { dueToday.isEmpty ? 0 : Double(doneCount) / Double(dueToday.count) }
    var nextUp: HabitSnapshot? { dueToday.first { !$0.isDone } }
}

struct HabitProvider: TimelineProvider {
    func placeholder(in context: Context) -> HabitEntry {
        .sample
    }

    func getSnapshot(in context: Context, completion: @escaping (HabitEntry) -> Void) {
        let entry = currentEntry()
        completion(context.isPreview && entry.habits.isEmpty ? .sample : entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HabitEntry>) -> Void) {
        // The app reloads the widget whenever a habit changes; otherwise refresh when a new day starts.
        let calendar = Calendar.current
        let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date()))!
        completion(Timeline(entries: [currentEntry()], policy: .after(midnight)))
    }

    private func currentEntry() -> HabitEntry {
        // The accent may have changed in the app since this widget last ran.
        AppSettings.shared.reload()
        let modelContext = ModelContext(SharedModelContainer.container)
        let descriptor = FetchDescriptor<Habit>(sortBy: [SortDescriptor(\.createdAt)])
        let habits = (try? modelContext.fetch(descriptor)) ?? []
        let today = Date()

        let snapshots = habits.enumerated().map { index, habit in
            HabitSnapshot(
                id: index,
                name: habit.name,
                unit: habit.countUnit,
                isScheduledToday: habit.isScheduled(on: today),
                count: habit.logsCount(on: today),
                target: max(habit.targetCount, 1),
                streak: habit.currentStreak,
                week: Self.week(of: habit, endingOn: today)
            )
        }
        return HabitEntry(date: today, habits: snapshots.sorted { $0.sortRank < $1.sortRank })
    }

    /// The last seven days, oldest first.
    private static func week(of habit: Habit, endingOn today: Date) -> [DayStatus] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: today)
        let created = calendar.startOfDay(for: habit.createdAt)
        return (0..<7).reversed().map { daysAgo in
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: start)!
            if day < created || !habit.isScheduled(on: day) { return .off }
            if habit.isCompleted(on: day) { return .done }
            return daysAgo == 0 ? .pending : .missed
        }
    }
}

struct HabitWidget: Widget {
    let kind: String = "HabitWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HabitProvider()) { entry in
            HabitWidgetView(entry: entry)
        }
        .configurationDisplayName("Today's Habits")
        .description("Your progress today, what's next, and your streaks.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

#Preview("Small", as: .systemSmall) {
    HabitWidget()
} timeline: {
    HabitEntry.sample
}

#Preview("Medium", as: .systemMedium) {
    HabitWidget()
} timeline: {
    HabitEntry.sample
}

#Preview("Large", as: .systemLarge) {
    HabitWidget()
} timeline: {
    HabitEntry.sample
}
