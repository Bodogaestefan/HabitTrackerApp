import ImageIO
import SwiftUI
import UIKit

/// The AI companion as the app and the widget see it: its name and motto, plus one picture per mood,
/// all stored in the app group. The app writes it through `CustomCharacterManager`.
enum CompanionStore {
    static let nameKey = "customCompanionName"
    static let speciesKey = "customCompanionSpecies"
    static let subjectKey = "customCompanionSubject"
    static let mottoKey = "customCompanionMotto"
    static let appearanceKey = "customCompanionAppearance"
    static let timestampKey = "customCompanionAvatarTimestamp"
    static let cutoutKey = "customCompanionAvatarIsCutout"
    /// Set while the companion is Sprout, the one every user starts with.
    static let isDefaultKey = "customCompanionIsDefault"

    private static var cache: [String: UIImage?] = [:]
    private static var cacheTimestamp: Double = -1

    static var defaults: UserDefaults? {
        UserDefaults(suiteName: SharedModelContainer.appGroupID)
    }

    /// The companion's name, or nil if none has been created yet.
    static var name: String? {
        guard let name = defaults?.string(forKey: nameKey), !name.isEmpty else { return nil }
        return name
    }

    static func fileName(for mood: CompanionMood) -> String {
        "custom_companion_\(mood.rawValue).png"
    }

    /// The same pose with the eyes closed, for companions that can blink.
    static func blinkFileName(for mood: CompanionMood) -> String {
        "custom_companion_\(mood.rawValue)_blink.png"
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

    /// Whether the companion is Sprout rather than one the user designed.
    static var isDefault: Bool {
        defaults?.bool(forKey: isDefaultKey) ?? false
    }

    /// The artwork for a mood, falling back to the normal pose if that mood is missing.
    static func image(for mood: CompanionMood) -> UIImage? {
        for name in [fileName(for: mood), fileName(for: .content)] {
            if let image = cachedImage(named: name) { return image }
        }
        return nil
    }

    /// The eyes-closed version of a mood's pose, or nil if the companion doesn't blink in that mood.
    static func blinkImage(for mood: CompanionMood) -> UIImage? {
        cachedImage(named: blinkFileName(for: mood))
    }

    private static func cachedImage(named name: String) -> UIImage? {
        let timestamp = defaults?.double(forKey: timestampKey) ?? 0
        if timestamp != cacheTimestamp {
            cache.removeAll()
            cacheTimestamp = timestamp
        }
        if let cached = cache[name] { return cached }
        let image = fileURL(named: name)
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { UIImage(data: $0) }
        cache[name] = image
        return image
    }

    /// A downscaled copy of the mood artwork for widgets. WidgetKit refuses to render images much
    /// larger than the widget itself, which leaves the widget stuck on its previous snapshot.
    static func thumbnail(for mood: CompanionMood, maxPixelSize: Int) -> UIImage? {
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ] as CFDictionary
        for name in [fileName(for: mood), fileName(for: .content)] {
            guard let url = fileURL(named: name),
                  let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { continue }
            return UIImage(cgImage: thumbnail)
        }
        return nil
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

    var title: String {
        switch self {
        case .energetic: return "Very Happy"
        case .content: return "Normal"
        case .lazy: return "Sad"
        }
    }

    var caption: String {
        switch self {
        case .energetic: return "full of energy today!"
        case .content: return "doing alright."
        case .lazy: return "feeling a little down..."
        }
    }

    /// The sky of the mood's scene, top to horizon. Shared by the home scene and the widget.
    var skyColors: [Color] {
        switch self {
        case .energetic:
            return [Color(red: 0.33, green: 0.65, blue: 0.98), Color(red: 0.58, green: 0.82, blue: 1.0), Color(red: 1.0, green: 0.91, blue: 0.70)]
        case .content:
            return [Color(red: 0.68, green: 0.78, blue: 0.97), Color(red: 0.85, green: 0.86, blue: 0.98), Color(red: 0.99, green: 0.90, blue: 0.84)]
        case .lazy:
            return [Color(red: 0.16, green: 0.20, blue: 0.32), Color(red: 0.27, green: 0.32, blue: 0.45), Color(red: 0.40, green: 0.45, blue: 0.56)]
        }
    }

    /// Text that reads well on top of `skyColors`.
    var textOnSky: Color {
        self == .lazy ? .white : Color(red: 0.12, green: 0.16, blue: 0.28)
    }
}
