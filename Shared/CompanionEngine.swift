import SwiftUI
import UIKit

public enum CustomAvatarStore {
    private static var cachedImage: UIImage? = nil
    private static var lastTimestamp: Double = -1

    public static func loadAvatarImage() -> UIImage? {
        let defaults = UserDefaults(suiteName: SharedModelContainer.appGroupID)
        let currentTimestamp = defaults?.double(forKey: "customCompanionAvatarTimestamp") ?? 0
        if let cached = cachedImage, lastTimestamp == currentTimestamp, lastTimestamp != 0 {
            return cached
        }
        guard let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedModelContainer.appGroupID) else { return nil }
        let fileURL = containerURL.appendingPathComponent("custom_companion_avatar.png")
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL),
              let image = UIImage(data: data) else {
            cachedImage = nil
            lastTimestamp = currentTimestamp
            return nil
        }
        cachedImage = image
        lastTimestamp = currentTimestamp
        return image
    }
}

enum CompanionSpecies: String, CaseIterable, Identifiable {
    case cat, dog, bird, fish, tortoise, hare, ladybug, custom

    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .custom:
            let defaults = UserDefaults(suiteName: SharedModelContainer.appGroupID)
            let customName = defaults?.string(forKey: "customCompanionSpecies") ?? ""
            return customName.isEmpty ? "Custom (AI)" : customName
        default:
            return rawValue.capitalized
        }
    }

    var symbolName: String {
        switch self {
        case .cat: return "cat.fill"
        case .dog: return "dog.fill"
        case .bird: return "bird.fill"
        case .fish: return "fish.fill"
        case .tortoise: return "tortoise.fill"
        case .hare: return "hare.fill"
        case .ladybug: return "ladybug.fill"
        case .custom:
            let defaults = UserDefaults(suiteName: SharedModelContainer.appGroupID)
            let customSymbol = defaults?.string(forKey: "customCompanionSymbol") ?? ""
            return customSymbol.isEmpty ? "sparkles" : customSymbol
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

        let loggedCount = dueToday.filter { $0.isCompleted(on: today) }.count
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
