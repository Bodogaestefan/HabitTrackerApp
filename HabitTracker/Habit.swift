import Foundation
import SwiftData

enum HabitType: String, Codable, CaseIterable {
    case binary = "Simple"
    case counter = "Counter"
}

@Model
final class Habit {
    var name: String
    var habitDescription: String?
    var createdAt: Date
    var reminderTime: Date?
    var scheduledWeekdays: [Int] = []
    var habitTypeRaw: String = HabitType.binary.rawValue
    var targetCount: Int = 1
    var countUnit: String?

    @Relationship(deleteRule: .cascade, inverse: \HabitLog.habit)
    var logs: [HabitLog] = []

    var habitType: HabitType {
        get { HabitType(rawValue: habitTypeRaw) ?? .binary }
        set { habitTypeRaw = newValue.rawValue }
    }

    init(
        name: String,
        habitDescription: String? = nil,
        reminderTime: Date? = nil,
        scheduledWeekdays: [Int] = [],
        habitType: HabitType = .binary,
        targetCount: Int = 1,
        countUnit: String? = nil
    ) {
        self.name = name
        self.habitDescription = habitDescription
        self.createdAt = Date()
        self.reminderTime = reminderTime
        self.scheduledWeekdays = scheduledWeekdays
        self.habitTypeRaw = habitType.rawValue
        self.targetCount = targetCount
        self.countUnit = countUnit
    }

    func isScheduled(on date: Date) -> Bool {
        guard !scheduledWeekdays.isEmpty else { return true }
        let weekday = Calendar.current.component(.weekday, from: date)
        return scheduledWeekdays.contains(weekday)
    }

    func logsCount(on date: Date) -> Int {
        let day = Calendar.current.startOfDay(for: date)
        return logs.filter { Calendar.current.isDate($0.completedOn, inSameDayAs: day) }.count
    }

    /// Progress for counter habits, like "3 of 8 glasses".
    func progressLabel(on date: Date) -> String {
        let unit = countUnit.map { $0.isEmpty ? "" : " \($0)" } ?? ""
        return "\(logsCount(on: date)) of \(targetCount)\(unit)"
    }

    func isCompleted(on date: Date) -> Bool {
        logsCount(on: date) >= targetCount
    }

    private func nextScheduledDate(after date: Date) -> Date {
        var cursor = Calendar.current.date(byAdding: .day, value: 1, to: date)!
        var guardCount = 0
        while !isScheduled(on: cursor) && guardCount < 7 {
            cursor = Calendar.current.date(byAdding: .day, value: 1, to: cursor)!
            guardCount += 1
        }
        return cursor
    }

    private var completedDates: Set<Date> {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: logs) { calendar.startOfDay(for: $0.completedOn) }
        return Set(grouped.filter { $0.value.count >= targetCount }.map { $0.key })
    }

    var currentStreak: Int {
        let dates = completedDates
        guard !dates.isEmpty else { return 0 }

        var streak = 0
        var cursor = Calendar.current.startOfDay(for: Date())

        if isScheduled(on: cursor) && !dates.contains(cursor) {
            cursor = Calendar.current.date(byAdding: .day, value: -1, to: cursor)!
        }

        while true {
            if isScheduled(on: cursor) {
                guard dates.contains(cursor) else { break }
                streak += 1
            }
            cursor = Calendar.current.date(byAdding: .day, value: -1, to: cursor)!
        }

        return streak
    }

    var longestStreak: Int {
        let dates = completedDates.sorted()
        guard !dates.isEmpty else { return 0 }

        var longest = 1
        var current = 1

        for i in 1..<dates.count {
            if nextScheduledDate(after: dates[i - 1]) == dates[i] {
                current += 1
                longest = max(longest, current)
            } else {
                current = 1
            }
        }
        return longest
    }
}
