import SwiftUI
import UIKit

struct CustomCharacterData: Equatable {
    var name: String
    var speciesTitle: String
    /// Exactly what the character is, in plain words (e.g. "snake plant"), so drawings stay true to the description.
    var subject: String
    var motto: String
    /// What the character looks like, fed to the image generator so every mood pose shows the same character.
    var appearance: String
}

/// The companion drawn once per mood, plus whether the background was removed.
struct CompanionArtwork {
    var poses: [CompanionMood: UIImage]
    var isCutout: Bool
    /// Moods Image Playground couldn't draw; they show the normal pose instead.
    var missingMoods: Set<CompanionMood> = []
    /// Moods the on-device check couldn't confirm after every redraw; they show the closest attempt.
    var unconfirmedMoods: Set<CompanionMood> = []

    /// The pose for a mood, falling back to the normal pose if that mood couldn't be drawn.
    func pose(for mood: CompanionMood) -> UIImage? {
        poses[mood] ?? poses[.content] ?? poses.values.first
    }
}

/// Saves and loads the companion in the app group, where the widget reads it through `CompanionStore`.
final class CustomCharacterManager {
    static let shared = CustomCharacterManager()

    private let defaults = CompanionStore.defaults

    private init() {}

    /// The saved companion, or nil if none has been created yet.
    func loadCharacter() -> CustomCharacterData? {
        guard let name = CompanionStore.name else { return nil }
        return CustomCharacterData(
            name: name,
            speciesTitle: defaults?.string(forKey: CompanionStore.speciesKey) ?? "",
            subject: defaults?.string(forKey: CompanionStore.subjectKey) ?? "",
            motto: defaults?.string(forKey: CompanionStore.mottoKey) ?? "",
            appearance: defaults?.string(forKey: CompanionStore.appearanceKey) ?? ""
        )
    }

    func save(character: CustomCharacterData) {
        defaults?.set(character.name, forKey: CompanionStore.nameKey)
        defaults?.set(character.speciesTitle, forKey: CompanionStore.speciesKey)
        defaults?.set(character.subject, forKey: CompanionStore.subjectKey)
        defaults?.set(character.motto, forKey: CompanionStore.mottoKey)
        defaults?.set(character.appearance, forKey: CompanionStore.appearanceKey)
    }

    /// The saved artwork, or nil if the companion has none.
    func loadArtwork() -> CompanionArtwork? {
        var poses: [CompanionMood: UIImage] = [:]
        for mood in CompanionMood.allCases {
            poses[mood] = CompanionStore.image(for: mood)
        }
        return poses.isEmpty ? nil : CompanionArtwork(poses: poses, isCutout: CompanionStore.isCutout)
    }

    func saveArtwork(_ artwork: CompanionArtwork) {
        for mood in CompanionMood.allCases {
            guard let data = artwork.pose(for: mood)?.pngData(),
                  let url = CompanionStore.fileURL(named: CompanionStore.fileName(for: mood)) else { continue }
            try? data.write(to: url, options: .atomic)
        }
        defaults?.set(artwork.isCutout, forKey: CompanionStore.cutoutKey)
        defaults?.set(Date().timeIntervalSince1970, forKey: CompanionStore.timestampKey)
    }

    func deleteArtwork() {
        for mood in CompanionMood.allCases {
            if let url = CompanionStore.fileURL(named: CompanionStore.fileName(for: mood)) {
                try? FileManager.default.removeItem(at: url)
            }
        }
        defaults?.removeObject(forKey: CompanionStore.cutoutKey)
        defaults?.set(Date().timeIntervalSince1970, forKey: CompanionStore.timestampKey)
    }

    /// Removes the companion and its artwork entirely.
    func deleteCharacter() {
        for key in [CompanionStore.nameKey, CompanionStore.speciesKey, CompanionStore.subjectKey, CompanionStore.mottoKey, CompanionStore.appearanceKey] {
            defaults?.removeObject(forKey: key)
        }
        deleteArtwork()
    }
}
