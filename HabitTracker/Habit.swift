import Foundation
import SwiftData

@Model
final class Habit {
    var name: String
    var habitDescription: String?
    var createdAt: Date
    var reminderTime: Date?
    var scheduledWeekdays: [Int] = []  // empty = every day. 1 = Sunday ... 7 = Saturday

    @Relationship(deleteRule: .cascade, inverse: \HabitLog.habit)
    var logs: [HabitLog] = []

    init(name: String, habitDescription: String? = nil, reminderTime: Date? = nil, scheduledWeekdays: [Int] = []) {
        self.name = name
        self.habitDescription = habitDescription
        self.createdAt = Date()
        self.reminderTime = reminderTime
        self.scheduledWeekdays = scheduledWeekdays
    }

    func isScheduled(on date: Date) -> Bool {
        guard !scheduledWeekdays.isEmpty else { return true }
        let weekday = Calendar.current.component(.weekday, from: date)
        return scheduledWeekdays.contains(weekday)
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

    var currentStreak: Int {
        let completedDates = Set(logs.map { Calendar.current.startOfDay(for: $0.completedOn) })
        guard !completedDates.isEmpty else { return 0 }

        var streak = 0
        var cursor = Calendar.current.startOfDay(for: Date())

        if isScheduled(on: cursor) && !completedDates.contains(cursor) {
            cursor = Calendar.current.date(byAdding: .day, value: -1, to: cursor)!
        }

        while true {
            if isScheduled(on: cursor) {
                guard completedDates.contains(cursor) else { break }
                streak += 1
            }
            cursor = Calendar.current.date(byAdding: .day, value: -1, to: cursor)!
        }

        return streak
    }

    var longestStreak: Int {
        let completedDates = Set(logs.map { Calendar.current.startOfDay(for: $0.completedOn) }).sorted()
        guard !completedDates.isEmpty else { return 0 }

        var longest = 1
        var current = 1

        for i in 1..<completedDates.count {
            let previous = completedDates[i - 1]
            let day = completedDates[i]
            if nextScheduledDate(after: previous) == day {
                current += 1
                longest = max(longest, current)
            } else {
                current = 1
            }
        }
        return longest
    }
}
