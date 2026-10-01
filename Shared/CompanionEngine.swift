import SwiftUI

enum CompanionSpecies: String, CaseIterable, Identifiable {
    case cat, dog, bird, fish, tortoise, hare, ladybug

    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }

    var symbolName: String {
        switch self {
        case .cat: return "cat.fill"
        case .dog: return "dog.fill"
        case .bird: return "bird.fill"
        case .fish: return "fish.fill"
        case .tortoise: return "tortoise.fill"
        case .hare: return "hare.fill"
        case .ladybug: return "ladybug.fill"
        }
    }
}

enum CompanionMood {
    case energetic, content, lazy

    static func calculate(from habits: [Habit]) -> CompanionMood {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let dueToday = habits.filter { $0.isScheduled(on: today) }
        guard !dueToday.isEmpty else { return .content }

        let loggedCount = dueToday.filter { habit in
            habit.logs.contains { calendar.isDate($0.completedOn, inSameDayAs: today) }
        }.count
        let rate = Double(loggedCount) / Double(dueToday.count)

        if rate >= 0.8 { return .energetic }
        if rate >= 0.4 { return .content }
        return .lazy
    }

    var caption: String {
        switch self {
        case .energetic: return "full of energy today!"
        case .content: return "doing alright."
        case .lazy: return "feeling a little lazy..."
        }
    }

    var accentColor: Color {
        switch self {
        case .energetic: return Theme.mint
        case .content: return Theme.amber
        case .lazy: return Theme.coral
        }
    }
}
