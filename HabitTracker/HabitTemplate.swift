import Foundation

/// A ready-made habit offered during onboarding.
struct HabitTemplate: Identifiable, Hashable {
    enum Area: String, CaseIterable, Identifiable {
        case health, mind, productivity, lifestyle

        var id: String { rawValue }

        var title: String {
            switch self {
            case .health: return "Health"
            case .mind: return "Mind"
            case .productivity: return "Focus"
            case .lifestyle: return "Lifestyle"
            }
        }

        var subtitle: String {
            switch self {
            case .health: return "Move, hydrate, sleep"
            case .mind: return "Calm, read, reflect"
            case .productivity: return "Plan and get things done"
            case .lifestyle: return "Home, people, learning"
            }
        }

        var icon: String {
            switch self {
            case .health: return "heart.fill"
            case .mind: return "brain.head.profile"
            case .productivity: return "target"
            case .lifestyle: return "house.fill"
            }
        }
    }

    let name: String
    let area: Area
    let icon: String
    var target: Int = 1
    var unit: String? = nil

    var id: String { name }

    var detail: String {
        if target > 1, let unit { return "\(target) \(unit) a day" }
        return "Every day"
    }

    func makeHabit() -> Habit {
        Habit(name: name, habitType: target > 1 ? .counter : .binary, targetCount: target, countUnit: unit)
    }

    static let all: [HabitTemplate] = [
        HabitTemplate(name: "Drink water", area: .health, icon: "drop.fill", target: 8, unit: "glasses"),
        HabitTemplate(name: "Walk for 30 minutes", area: .health, icon: "figure.walk"),
        HabitTemplate(name: "Stretch for 5 minutes", area: .health, icon: "figure.flexibility"),
        HabitTemplate(name: "Sleep before 11 pm", area: .health, icon: "moon.stars.fill"),
        HabitTemplate(name: "Meditate for 10 minutes", area: .mind, icon: "brain.head.profile"),
        HabitTemplate(name: "Read 10 pages", area: .mind, icon: "book.fill"),
        HabitTemplate(name: "Journal", area: .mind, icon: "pencil.and.scribble"),
        HabitTemplate(name: "Note 3 things I'm grateful for", area: .mind, icon: "heart.text.square"),
        HabitTemplate(name: "Plan tomorrow", area: .productivity, icon: "checklist"),
        HabitTemplate(name: "1 hour of deep work", area: .productivity, icon: "timer"),
        HabitTemplate(name: "No phone for the first hour", area: .productivity, icon: "iphone.slash"),
        HabitTemplate(name: "Clear my inbox", area: .productivity, icon: "tray"),
        HabitTemplate(name: "Cook a healthy meal", area: .lifestyle, icon: "fork.knife"),
        HabitTemplate(name: "Tidy up for 10 minutes", area: .lifestyle, icon: "sparkles"),
        HabitTemplate(name: "Call a friend or family", area: .lifestyle, icon: "phone.fill"),
        HabitTemplate(name: "Practice a language", area: .lifestyle, icon: "character.bubble")
    ]
}
