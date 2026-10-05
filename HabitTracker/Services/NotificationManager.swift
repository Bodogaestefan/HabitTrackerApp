import Foundation
import UserNotifications
import SwiftData

enum NotificationManager {
    private static let prefix = "habit-reminder-"
    private static var center: UNUserNotificationCenter { .current() }

    /// Asks for permission if it hasn't been decided yet. Returns whether reminders can be shown.
    @discardableResult
    static func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Replaces a habit's reminders: one per scheduled weekday, or a single daily one for every-day habits.
    static func schedule(for habit: Habit) {
        cancel(for: habit)
        guard let reminderTime = habit.reminderTime else { return }

        let content = UNMutableNotificationContent()
        content.title = habit.name
        content.body = habit.habitDescription?.isEmpty == false ? habit.habitDescription! : "Time to check in on this habit."
        content.sound = .default

        let time = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        let base = identifier(for: habit)
        if habit.scheduledWeekdays.isEmpty {
            add(base, content: content, matching: time)
        } else {
            for weekday in habit.scheduledWeekdays {
                var components = time
                components.weekday = weekday
                add("\(base)-\(weekday)", content: content, matching: components)
            }
        }
    }

    static func cancel(for habit: Habit) {
        let base = identifier(for: habit)
        center.removePendingNotificationRequests(withIdentifiers: [base] + (1...7).map { "\(base)-\($0)" })
    }

    /// Clears every habit reminder and schedules them again. This also removes reminders saved under
    /// identifiers from earlier versions, which would otherwise keep firing as duplicates.
    static func rescheduleAll(_ habits: [Habit]) async {
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })
        habits.forEach(schedule)
    }

    private static func add(_ identifier: String, content: UNNotificationContent, matching components: DateComponents) {
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }

    /// Stable for the habit's lifetime. `persistentModelID` can still be a temporary ID right after insertion,
    /// which made later cancels miss.
    private static func identifier(for habit: Habit) -> String {
        "\(prefix)\(Int(habit.createdAt.timeIntervalSince1970 * 1000))"
    }
}
