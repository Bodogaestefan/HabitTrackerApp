import SwiftUI
import SwiftData

struct CounterControl: View {
    @Environment(\.modelContext) private var modelContext
    let habit: Habit

    @State private var bounceTrigger = false

    private var today: Date { Calendar.current.startOfDay(for: Date()) }
    private var count: Int { habit.logsCount(on: today) }
    private var target: Int { habit.targetCount }
    private var isComplete: Bool { count >= target }

    var body: some View {
        // One ring that fills with each tap and becomes a check at the goal, matching yes/no habits.
        Button(action: increment) {
            ZStack {
                if isComplete {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title)
                        .foregroundStyle(Theme.accent)
                } else {
                    Circle()
                        .stroke(Color.gray.opacity(0.25), lineWidth: 3)
                    Circle()
                        .trim(from: 0, to: CGFloat(count) / CGFloat(max(target, 1)))
                        .stroke(Theme.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(count)")
                        .font(.system(.footnote, design: .rounded, weight: .bold))
                        .foregroundStyle(count > 0 ? Theme.accentText : .secondary)
                        .contentTransition(.numericText())
                }
            }
            .frame(width: 30, height: 30)
            .scaleEffect(bounceTrigger ? 1.12 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.5), value: bounceTrigger)
            .animation(.snappy, value: count)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Undo One", systemImage: "minus.circle") { setCount(to: count - 1) }
                .disabled(count == 0)
            Button("Reset Today", systemImage: "arrow.counterclockwise", role: .destructive) { setCount(to: 0) }
                .disabled(count == 0)
        }
        .sensoryFeedback(trigger: count) { old, new in
            new >= target && old < target ? .success : .increase
        }
        .accessibilityLabel(habit.name)
        .accessibilityValue(habit.progressLabel(on: today))
        .accessibilityHint(isComplete ? "Done for today" : "Adds one")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: increment()
            case .decrement: setCount(to: count - 1)
            @unknown default: break
            }
        }
    }

    private func increment() {
        guard count < target else { return }
        let log = HabitLog(completedOn: today)
        log.habit = habit
        modelContext.insert(log)
        bounceTrigger.toggle()
        WidgetRefresher.reloadAll(after: modelContext)
    }

    private func setCount(to newValue: Int) {
        let clamped = max(0, min(newValue, target))
        let todaysLogs = habit.logs.filter { Calendar.current.isDate($0.completedOn, inSameDayAs: today) }

        if clamped < todaysLogs.count {
            for log in todaysLogs.suffix(todaysLogs.count - clamped) {
                modelContext.delete(log)
            }
        } else if clamped > todaysLogs.count {
            let added = clamped - todaysLogs.count
            for _ in 0..<added {
                let log = HabitLog(completedOn: today)
                log.habit = habit
                modelContext.insert(log)
            }
        }
        bounceTrigger.toggle()
        WidgetRefresher.reloadAll(after: modelContext)
    }
}
