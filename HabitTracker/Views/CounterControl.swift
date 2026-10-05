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
        HStack(spacing: 6) {
            if target <= 8 {
                ForEach(0..<target, id: \.self) { index in
                    Circle()
                        .fill(index < count ? Theme.mint : Color.gray.opacity(0.18))
                        .frame(width: 15, height: 15)
                        .scaleEffect(index == count - 1 && bounceTrigger ? 1.3 : 1.0)
                        .animation(.spring(response: 0.3, dampingFraction: 0.5), value: bounceTrigger)
                        .onTapGesture {
                            setCount(to: index < count ? index : index + 1)
                        }
                }
            } else {
                Button(action: increment) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(isComplete ? Theme.mint.opacity(0.35) : Theme.mint)
                }
                .buttonStyle(.plain)
                .disabled(isComplete)

                Text(countLabel)
                    .font(.system(.footnote, design: .rounded, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .sensoryFeedback(.increase, trigger: count)
    }

    private var countLabel: String {
        if let unit = habit.countUnit, !unit.isEmpty {
            return "\(count)/\(target) \(unit)"
        }
        return "\(count)/\(target)"
    }

    private func increment() {
        guard count < target else { return }
        let log = HabitLog(completedOn: today)
        log.habit = habit
        modelContext.insert(log)
        CompanionProgress.recordCompletion()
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
            CompanionProgress.recordCompletion(by: added)
        }
        bounceTrigger.toggle()
        WidgetRefresher.reloadAll(after: modelContext)
    }
}
