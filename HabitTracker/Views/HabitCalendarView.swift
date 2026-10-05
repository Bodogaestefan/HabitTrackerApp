import SwiftUI
import SwiftData

struct HabitCalendarView: View {
    @Environment(\.modelContext) private var modelContext
    let habit: Habit

    @State private var displayedMonth: Date = Calendar.current.startOfDay(for: Date())

    private let columns = Array(repeating: GridItem(.flexible()), count: 7)
    private let calendar = Calendar.current
    private let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "d"
        return formatter
    }()

    var body: some View {
        VStack(spacing: 12) {
            monthHeader

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                ForEach(Array(daysInMonth.enumerated()), id: \.offset) { _, day in
                    if let day {
                        dayCell(for: day)
                    } else {
                        Color.clear
                    }
                }
            }
        }
    }

    private var monthHeader: some View {
        HStack {
            Button(action: { changeMonth(by: -1) }) {
                Image(systemName: "chevron.left")
            }
            Spacer()
            Text(displayedMonth, format: .dateTime.month(.wide).year())
                .font(.headline)
            Spacer()
            Button(action: { changeMonth(by: 1) }) {
                Image(systemName: "chevron.right")
            }
        }
    }

    private var weekdaySymbols: [String] {
        calendar.shortWeekdaySymbols
    }

    private var daysInMonth: [Date?] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: displayedMonth),
              let firstWeekday = calendar.dateComponents([.weekday], from: monthInterval.start).weekday
        else { return [] }

        let leadingEmptyDays = firstWeekday - calendar.firstWeekday
        let daysInMonthCount = calendar.range(of: .day, in: .month, for: displayedMonth)?.count ?? 30

        var days: [Date?] = Array(repeating: nil, count: max(0, leadingEmptyDays))
        for dayOffset in 0..<daysInMonthCount {
            if let date = calendar.date(byAdding: .day, value: dayOffset, to: monthInterval.start) {
                days.append(date)
            }
        }
        return days
    }

    private func dayCell(for day: Date) -> some View {
        let isCompleted = habit.isCompleted(on: day)
        let isFuture = day > calendar.startOfDay(for: Date())
        let isScheduledDay = habit.isScheduled(on: day)

        return VStack(spacing: 2) {
            Text(dayFormatter.string(from: day))
                .font(.callout)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(isCompleted ? Color.green : Color.clear)
                .foregroundStyle(isCompleted ? .white : (isFuture ? .secondary.opacity(0.3) : (isScheduledDay ? .primary : .secondary.opacity(0.35))))
                .clipShape(Circle())

            Circle()
                .fill(isScheduledDay && !isCompleted ? Theme.mint.opacity(0.5) : .clear)
                .frame(width: 4, height: 4)
        }
        .onTapGesture {
            guard !isFuture else { return }
            toggleDay(day)
        }
    }

    private func changeMonth(by value: Int) {
        if let newMonth = calendar.date(byAdding: .month, value: value, to: displayedMonth) {
            displayedMonth = newMonth
        }
    }

    private func toggleDay(_ day: Date) {
        let dayStart = calendar.startOfDay(for: day)
        let existingLogs = habit.logs.filter { calendar.isDate($0.completedOn, inSameDayAs: dayStart) }

        if existingLogs.count >= habit.targetCount {
            for log in existingLogs { modelContext.delete(log) }
        } else {
            let added = habit.targetCount - existingLogs.count
            for _ in 0..<added {
                let log = HabitLog(completedOn: dayStart)
                log.habit = habit
                modelContext.insert(log)
            }
            CompanionProgress.recordCompletion(by: added)
        }
        WidgetRefresher.reloadAll(after: modelContext)
    }
}
