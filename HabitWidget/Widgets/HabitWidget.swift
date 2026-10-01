import WidgetKit
import SwiftUI
import SwiftData

struct HabitEntry: TimelineEntry {
    let date: Date
    let habitName: String
    let habitDescription: String?
    let isLoggedToday: Bool
    let currentStreak: Int
    let isScheduledToday: Bool
    let currentCount: Int
    let targetCount: Int
}

struct HabitProvider: TimelineProvider {
    func placeholder(in context: Context) -> HabitEntry {
        HabitEntry(date: Date(), habitName: "Drink water", habitDescription: nil, isLoggedToday: true, currentStreak: 4, isScheduledToday: true, currentCount: 1, targetCount: 1)
    }

    func getSnapshot(in context: Context, completion: @escaping (HabitEntry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HabitEntry>) -> Void) {
        let modelContext = ModelContext(SharedModelContainer.container)
        let descriptor = FetchDescriptor<Habit>(sortBy: [SortDescriptor(\.createdAt)])
        let habits = (try? modelContext.fetch(descriptor)) ?? []

        guard !habits.isEmpty else {
            let entry = HabitEntry(date: Date(), habitName: "No habits yet", habitDescription: nil, isLoggedToday: false, currentStreak: 0, isScheduledToday: true, currentCount: 0, targetCount: 1)
            completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(3600))))
            return
        }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let minutesPerHabit = 30

        var entries: [HabitEntry] = []
        for (index, habit) in habits.enumerated() {
            let entryDate = calendar.date(byAdding: .minute, value: index * minutesPerHabit, to: Date())!
            let isLogged = habit.isCompleted(on: today)
            let isScheduledToday = habit.isScheduled(on: today)

            entries.append(HabitEntry(
                date: entryDate,
                habitName: habit.name,
                habitDescription: habit.habitDescription,
                isLoggedToday: isLogged,
                currentStreak: habit.currentStreak,
                isScheduledToday: isScheduledToday,
                currentCount: habit.logsCount(on: today),
                targetCount: habit.targetCount
            ))
        }

        let timeline = Timeline(entries: entries, policy: .atEnd)
        completion(timeline)
    }
}

struct HabitWidgetView: View {
    var entry: HabitEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: !entry.isScheduledToday ? "moon.zzz.fill" : (entry.isLoggedToday ? "checkmark.circle.fill" : "circle"))
                    .foregroundStyle(!entry.isScheduledToday ? .gray : (entry.isLoggedToday ? .green : .secondary))
                Spacer()
                if entry.currentStreak > 0 {
                    Text("\(entry.currentStreak)🔥")
                        .font(.caption)
                        .bold()
                }
            }

            Spacer()

            Text(entry.habitName)
                .font(.headline)
                .lineLimit(2)

            Text(entry.targetCount > 1 ? "\(entry.currentCount)/\(entry.targetCount)" : (entry.isLoggedToday ? "Done today" : "Not logged yet"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
    }
}

struct HabitWidget: Widget {
    let kind: String = "HabitWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HabitProvider()) { entry in
            HabitWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Habit Tracker")
        .description("Cycles through your habits and shows today's status.")
        .supportedFamilies([.systemSmall])
    }
}
