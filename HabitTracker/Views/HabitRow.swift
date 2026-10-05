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
            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.15), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: min(CGFloat(habit.currentStreak) / 30, 1))
                    .stroke(Theme.streakGradient(for: habit.currentStreak), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(habit.currentStreak)")
                    .font(.system(.callout, design: .rounded, weight: .bold))
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name)
                    .font(.system(.body, design: .rounded, weight: .semibold))
                if let description = habit.habitDescription, !description.isEmpty {
                    Text(description)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            if habit.habitType == .binary {
                Button(action: logToday) {
                    Image(systemName: isScheduledToday ? (isLoggedToday ? "checkmark.circle.fill" : "circle") : "moon.zzz.fill")
                        .font(.title)
                        .foregroundStyle(isScheduledToday ? (isLoggedToday ? Theme.mint : .gray.opacity(0.3)) : .gray.opacity(0.25))
                        .scaleEffect(justLogged ? 1.25 : 1.0)
                }
                .buttonStyle(.plain)
                .disabled(!isScheduledToday)
                .sensoryFeedback(.success, trigger: isLoggedToday)
            } else {
                CounterControl(habit: habit)
            }
        }
        .padding(14)
        .cardStyle()
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: habit.currentStreak)
    }

    private func logToday() {
        guard isScheduledToday, !isLoggedToday else { return }
        let today = Calendar.current.startOfDay(for: Date())
        let log = HabitLog(completedOn: today)
        log.habit = habit
        modelContext.insert(log)
        CompanionProgress.recordCompletion()

        withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
            justLogged = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            withAnimation { justLogged = false }
        }
        WidgetRefresher.reloadAll(after: modelContext)
    }
}
