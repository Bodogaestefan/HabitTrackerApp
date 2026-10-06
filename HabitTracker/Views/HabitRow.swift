import SwiftUI
import SwiftData

struct HabitRow: View {
    @Environment(\.modelContext) private var modelContext
    let habit: Habit

    @State private var justLogged = false

    private var isLoggedToday: Bool {
        habit.isCompleted(on: Calendar.current.startOfDay(for: Date()))
    }

    private var isScheduledToday: Bool {
        habit.isScheduled(on: Calendar.current.startOfDay(for: Date()))
    }

    var body: some View {
        HStack(spacing: 16) {
            StreakBadge(streak: habit.currentStreak)

            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name)
                    .font(.system(.body, design: .rounded, weight: .semibold))
                if habit.habitType == .counter {
                    Text(habit.progressLabel(on: .now))
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                } else if let description = habit.habitDescription, !description.isEmpty {
                    Text(description)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            if habit.habitType == .binary {
                Button(action: toggleToday) {
                    Image(systemName: isScheduledToday ? (isLoggedToday ? "checkmark.circle.fill" : "circle") : "moon.zzz.fill")
                        .font(.title)
                        .foregroundStyle(isScheduledToday ? (isLoggedToday ? Theme.accent : .gray.opacity(0.3)) : .gray.opacity(0.25))
                        .scaleEffect(justLogged ? 1.25 : 1.0)
                }
                .buttonStyle(.plain)
                .disabled(!isScheduledToday)
                .sensoryFeedback(trigger: isLoggedToday) { _, done in done ? .success : .impact(weight: .light) }
                .accessibilityLabel(isLoggedToday ? "Mark \(habit.name) as not done" : "Mark \(habit.name) as done")
            } else {
                CounterControl(habit: habit)
            }
        }
        .padding(14)
        .cardStyle()
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: habit.currentStreak)
    }

    /// Checks the habit off for today, or un-checks it if it's already done.
    private func toggleToday() {
        guard isScheduledToday else { return }
        let today = Calendar.current.startOfDay(for: Date())
        if isLoggedToday {
            for log in habit.logs where Calendar.current.isDate(log.completedOn, inSameDayAs: today) {
                modelContext.delete(log)
            }
            WidgetRefresher.reloadAll(after: modelContext)
            return
        }
        let log = HabitLog(completedOn: today)
        log.habit = habit
        modelContext.insert(log)

        withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
            justLogged = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            withAnimation { justLogged = false }
        }
        WidgetRefresher.reloadAll(after: modelContext)
    }
}

/// The current streak as a compact flame badge.
private struct StreakBadge: View {
    let streak: Int

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: "flame.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(streak > 0 ? Theme.streak : Color.secondary.opacity(0.4))
            Text("\(streak)")
                .font(.system(.callout, design: .rounded, weight: .bold))
                .contentTransition(.numericText())
        }
        .frame(width: 44, height: 44)
        .background((streak > 0 ? Theme.streak : Color.secondary).opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(streak) day streak")
    }
}
