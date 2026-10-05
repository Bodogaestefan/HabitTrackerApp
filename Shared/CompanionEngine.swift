import ImageIO
import SwiftUI
import UIKit

/// Reads the custom companion's artwork from the app group: one picture per mood,
/// shared by the app and the widget.
enum CustomAvatarStore {
    static let legacyFileName = "custom_companion_avatar.png"
    static let timestampKey = "customCompanionAvatarTimestamp"
    static let cutoutKey = "customCompanionAvatarIsCutout"

    private static var cache: [String: UIImage?] = [:]
    private static var cacheTimestamp: Double = -1

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: SharedModelContainer.appGroupID)
    }

    static func fileName(for mood: CompanionMood) -> String {
        "custom_companion_\(mood.rawValue).png"
    }

    static func fileURL(named name: String) -> URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: SharedModelContainer.appGroupID)?
            .appendingPathComponent(name)
    }

    /// Whether the artwork had its background removed, so it can be shown unframed.
    static var isCutout: Bool {
        defaults?.bool(forKey: cutoutKey) ?? false
    }

    /// The artwork for a mood, falling back to the calm pose and then to an older single-picture avatar.
    static func loadAvatarImage(for mood: CompanionMood = .content) -> UIImage? {
        let timestamp = defaults?.double(forKey: timestampKey) ?? 0
        if timestamp != cacheTimestamp {
            cache.removeAll()
            cacheTimestamp = timestamp
        }
        for name in [fileName(for: mood), fileName(for: .content), legacyFileName] {
            if let image = image(named: name) {
                return image
            }
        }
        return nil
    }

    /// A downscaled copy of the mood artwork for widgets. WidgetKit refuses to render images much
    /// larger than the widget itself, which leaves the widget stuck on its previous snapshot.
    static func loadAvatarThumbnail(for mood: CompanionMood, maxPixelSize: Int) -> UIImage? {
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ] as CFDictionary
        for name in [fileName(for: mood), fileName(for: .content), legacyFileName] {
            guard let url = fileURL(named: name),
                  let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { continue }
            return UIImage(cgImage: thumbnail)
        }
        return nil
    }

    private static func image(named name: String) -> UIImage? {
        if let cached = cache[name] {
            return cached
        }
        let image = fileURL(named: name)
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { UIImage(data: $0) }
        cache[name] = image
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

enum CompanionMood: String, CaseIterable {
    case energetic, content, lazy

    /// Higher is happier; tells a mood lift from a slump.
    var rank: Int {
        switch self {
        case .lazy: return 0
        case .content: return 1
        case .energetic: return 2
        }
    }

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
