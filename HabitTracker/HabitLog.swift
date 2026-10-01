import Foundation
import SwiftData

@Model
final class HabitLog {
    var completedOn: Date
    var notes: String?
    var habit: Habit?

    init(completedOn: Date, notes: String? = nil) {
        self.completedOn = completedOn
        self.notes = notes
    }
}
