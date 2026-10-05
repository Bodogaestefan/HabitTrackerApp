import WidgetKit
import SwiftUI

/// One habit as the widget shows it: plain values, so the views don't touch SwiftData.
struct HabitSnapshot: Identifiable {
    let id: Int
    let name: String
    let unit: String?
    let isScheduledToday: Bool
    let count: Int
    let target: Int
    let streak: Int
    /// The last seven days, oldest first.
    let week: [DayStatus]

    var isDone: Bool { count >= target }
    var isCounter: Bool { target > 1 }
    var progress: Double { min(Double(count) / Double(target), 1) }

    /// Still to do today, then done, then not scheduled today.
    var sortRank: Int {
        if !isScheduledToday { return 2 }
        return isDone ? 1 : 0
    }

    var statusText: String {
        if !isScheduledToday { return "Rest day" }
        if isCounter {
            let unit = unit.map { " \($0)" } ?? ""
            return "\(count)/\(target)\(unit)"
        }
        return isDone ? "Done" : "To do"
    }
}

enum DayStatus {
    case done, missed, pending, off
}

extension HabitEntry {
    static let sample = HabitEntry(date: .now, habits: [
        HabitSnapshot(id: 0, name: "Read 20 pages before bed", unit: nil, isScheduledToday: true, count: 0, target: 1, streak: 12,
                      week: [.done, .done, .missed, .done, .done, .done, .pending]),
        HabitSnapshot(id: 1, name: "Drink water", unit: "glasses", isScheduledToday: true, count: 5, target: 8, streak: 4,
                      week: [.done, .done, .done, .missed, .done, .done, .pending]),
        HabitSnapshot(id: 2, name: "Morning stretch", unit: nil, isScheduledToday: true, count: 1, target: 1, streak: 21,
                      week: [.done, .done, .done, .done, .done, .done, .done]),
        HabitSnapshot(id: 3, name: "Practice Spanish", unit: nil, isScheduledToday: true, count: 1, target: 1, streak: 3,
                      week: [.off, .missed, .done, .off, .done, .done, .done]),
        HabitSnapshot(id: 4, name: "Gym", unit: nil, isScheduledToday: false, count: 0, target: 1, streak: 6,
                      week: [.done, .off, .done, .off, .done, .off, .off])
    ])
}

struct HabitWidgetView: View {
    let entry: HabitEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        content
            .containerBackground(for: .widget) {
                LinearGradient(
                    colors: [Theme.mint.opacity(0.16), Color(uiColor: .systemBackground)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .systemMedium: MediumHabitView(entry: entry)
        case .systemLarge: LargeHabitView(entry: entry)
        case .accessoryCircular: CircularHabitView(entry: entry)
        case .accessoryRectangular: RectangularHabitView(entry: entry)
        case .accessoryInline: Text(entry.inlineSummary)
        default: SmallHabitView(entry: entry)
        }
    }
}

// MARK: - Home screen

private struct SmallHabitView: View {
    let entry: HabitEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HeaderLabel(date: entry.date)
            Spacer(minLength: 6)
            HStack {
                Spacer()
                SummaryRing(entry: entry, size: 70, lineWidth: 8)
                Spacer()
            }
            Spacer(minLength: 6)
            NextUpLabel(entry: entry)
        }
    }
}

private struct MediumHabitView: View {
    let entry: HabitEntry

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                HeaderLabel(date: entry.date)
                Spacer(minLength: 4)
                SummaryRing(entry: entry, size: 74, lineWidth: 8)
                Spacer(minLength: 4)
                Text(entry.summaryText)
                    .font(.system(.caption2, design: .rounded, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: 92, alignment: .leading)

            HabitList(habits: entry.habits, limit: 4, showsWeek: false)
        }
    }
}

private struct LargeHabitView: View {
    let entry: HabitEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                SummaryRing(entry: entry, size: 52, lineWidth: 6)
                VStack(alignment: .leading, spacing: 2) {
                    HeaderLabel(date: entry.date)
                    Text(entry.summaryText)
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    if let next = entry.nextUp {
                        Text("Next: \(next.name)")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }

            Divider()

            HStack {
                Spacer()
                WeekdayLetters(endingOn: entry.date)
            }
            .padding(.bottom, -4)

            HabitList(habits: entry.habits, limit: 6, showsWeek: true)
        }
    }
}

// MARK: - Lock screen

private struct CircularHabitView: View {
    let entry: HabitEntry

    var body: some View {
        Gauge(value: entry.progress) {
            Image(systemName: "checkmark")
        } currentValueLabel: {
            Text("\(entry.doneCount)/\(entry.dueToday.count)")
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
    }
}

private struct RectangularHabitView: View {
    let entry: HabitEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Habits \(entry.doneCount)/\(entry.dueToday.count)")
                .font(.headline)
                .widgetAccentable()
            Gauge(value: entry.progress) { EmptyView() }
                .gaugeStyle(.accessoryLinearCapacity)
            Text(entry.nextUp.map { "Next: \($0.name)" } ?? entry.summaryText)
                .font(.caption)
                .lineLimit(1)
        }
    }
}

// MARK: - Building blocks

private struct HeaderLabel: View {
    let date: Date

    var body: some View {
        Text(date, format: .dateTime.weekday(.wide))
            .font(.system(.caption, design: .rounded, weight: .bold))
            .foregroundStyle(Theme.mintDeep)
            .textCase(.uppercase)
    }
}

private struct SummaryRing: View {
    let entry: HabitEntry
    let size: CGFloat
    let lineWidth: CGFloat

    var body: some View {
        ZStack {
            ProgressRing(progress: entry.progress, lineWidth: lineWidth)
            if !entry.dueToday.isEmpty, entry.progress >= 1 {
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.32, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.mintDeep)
            } else {
                VStack(spacing: -2) {
                    Text("\(entry.doneCount)")
                        .font(.system(size: size * 0.32, weight: .bold, design: .rounded))
                    Text("of \(entry.dueToday.count)")
                        .font(.system(size: size * 0.14, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
    }
}

private struct ProgressRing: View {
    let progress: Double
    let lineWidth: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.mint.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(progress, 0.001))
                .stroke(
                    LinearGradient(colors: [Theme.mint, Theme.mintDeep], startPoint: .top, endPoint: .bottom),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .opacity(progress > 0 ? 1 : 0)
                .widgetAccentable()
        }
    }
}

private struct NextUpLabel: View {
    let entry: HabitEntry

    var body: some View {
        if let next = entry.nextUp {
            VStack(alignment: .leading, spacing: 1) {
                Text("Next up")
                    .font(.system(.caption2, design: .rounded, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(next.name)
                    .font(.system(.footnote, design: .rounded, weight: .semibold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
        } else {
            Text(entry.summaryText)
                .font(.system(.footnote, design: .rounded, weight: .semibold))
                .lineLimit(2)
        }
    }
}

private struct HabitList: View {
    let habits: [HabitSnapshot]
    let limit: Int
    let showsWeek: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: showsWeek ? 9 : 7) {
            if habits.isEmpty {
                Text("Add a habit in the app to see it here.")
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            ForEach(habits.prefix(limit)) { habit in
                HabitRowView(habit: habit, showsWeek: showsWeek)
            }
            if habits.count > limit {
                Text("+\(habits.count - limit) more")
                    .font(.system(.caption2, design: .rounded, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct HabitRowView: View {
    let habit: HabitSnapshot
    let showsWeek: Bool

    var body: some View {
        HStack(spacing: 8) {
            StatusIcon(habit: habit)

            VStack(alignment: .leading, spacing: 0) {
                Text(habit.name)
                    .font(.system(.footnote, design: .rounded, weight: .semibold))
                    .foregroundStyle(habit.isScheduledToday ? .primary : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .strikethrough(habit.isDone && !habit.isCounter, color: .secondary)
                HStack(spacing: 6) {
                    Text(habit.statusText)
                    if habit.streak > 0 {
                        HStack(spacing: 1) {
                            Image(systemName: "flame.fill")
                            Text("\(habit.streak)")
                        }
                        .foregroundStyle(.orange)
                    }
                }
                .font(.system(.caption2, design: .rounded, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            .layoutPriority(1)

            Spacer(minLength: 0)

            if showsWeek {
                WeekStrip(days: habit.week)
            }
        }
    }
}

private struct StatusIcon: View {
    let habit: HabitSnapshot

    var body: some View {
        ZStack {
            if !habit.isScheduledToday {
                Image(systemName: "moon.zzz.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
            } else if habit.isDone {
                Circle().fill(Theme.mint)
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundStyle(.white)
            } else if habit.isCounter {
                ProgressRing(progress: habit.progress, lineWidth: 3)
            } else {
                Circle().stroke(Theme.mint.opacity(0.5), lineWidth: 2)
            }
        }
        .frame(width: 20, height: 20)
        .widgetAccentable()
    }
}

/// Weekday initials lined up above `WeekStrip`, today on the right.
private struct WeekdayLetters: View {
    let endingOn: Date

    var body: some View {
        let calendar = Calendar.current
        let symbols = calendar.veryShortWeekdaySymbols
        HStack(spacing: 4) {
            ForEach((0..<7).reversed(), id: \.self) { daysAgo in
                let day = calendar.date(byAdding: .day, value: -daysAgo, to: endingOn)!
                Text(symbols[calendar.component(.weekday, from: day) - 1])
                    .font(.system(size: 8, weight: daysAgo == 0 ? .bold : .medium, design: .rounded))
                    .foregroundStyle(daysAgo == 0 ? Theme.mintDeep : .secondary)
                    .frame(width: 9)
            }
        }
    }
}

/// Seven dots for the last seven days, today on the right.
private struct WeekStrip: View {
    let days: [DayStatus]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                Circle()
                    .fill(fill(for: day))
                    .overlay(Circle().stroke(Theme.mint, lineWidth: day == .pending ? 1.5 : 0))
                    .frame(width: 9, height: 9)
            }
        }
    }

    private func fill(for day: DayStatus) -> Color {
        switch day {
        case .done: return Theme.mint
        case .missed: return Theme.coral.opacity(0.55)
        case .pending: return .clear
        case .off: return Color.secondary.opacity(0.18)
        }
    }
}

private extension HabitEntry {
    var summaryText: String {
        let due = dueToday.count
        if habits.isEmpty { return "No habits yet" }
        if due == 0 { return "Rest day" }
        if doneCount == due { return "All done today" }
        return "\(due - doneCount) left today"
    }

    var inlineSummary: String {
        dueToday.isEmpty ? "No habits due today" : "\(doneCount) of \(dueToday.count) habits done"
    }
}
