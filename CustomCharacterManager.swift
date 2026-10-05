import SwiftUI
import UIKit

struct CustomCharacterData: Codable, Equatable, Sendable {
    var name: String
    var speciesTitle: String
    var iconSymbol: String
    var motto: String
    var colorSchemeRaw: String
    /// What the character looks like, fed to the image generator so every mood pose shows the same character.
    var appearance: String

    var colorScheme: CompanionColorScheme {
        get { CompanionColorScheme(rawValue: colorSchemeRaw) ?? .galaxy }
        set { colorSchemeRaw = newValue.rawValue }
    }

    init(
        name: String = "Nova",
        speciesTitle: String = "Cosmic Drake",
        iconSymbol: String = "sparkles",
        motto: String = "Every small habit illuminates the cosmos.",
        colorScheme: CompanionColorScheme = .galaxy,
        appearance: String = ""
    ) {
        self.name = name
        self.speciesTitle = speciesTitle
        self.iconSymbol = iconSymbol
        self.motto = motto
        self.colorSchemeRaw = colorScheme.rawValue
        self.appearance = appearance
    }
}

/// The companion drawn once per mood, plus whether the background was removed.
struct CompanionArtwork {
    var poses: [CompanionMood: UIImage]
    var isCutout: Bool
    /// Moods Image Playground couldn't draw; they show the normal pose instead.
    var missingMoods: Set<CompanionMood> = []
    /// Moods the on-device check couldn't confirm after every redraw; they show the closest attempt.
    var unconfirmedMoods: Set<CompanionMood> = []

    /// The pose for a mood, falling back to the calm pose if that mood couldn't be drawn.
    func pose(for mood: CompanionMood) -> UIImage? {
        poses[mood] ?? poses[.content] ?? poses.values.first
    }
}

final class CustomCharacterManager: @unchecked Sendable {
    static let shared = CustomCharacterManager()

    private let defaults = UserDefaults(suiteName: SharedModelContainer.appGroupID)
    private let legacyUpgradeKey = "customCompanionLegacyAvatarUpgraded"

    private init() {}

    func loadCustomCharacter() -> CustomCharacterData {
        let name = defaults?.string(forKey: "customCompanionName") ?? "Nova"
        let species = defaults?.string(forKey: "customCompanionSpecies") ?? "Cosmic Drake"
        let symbol = defaults?.string(forKey: "customCompanionSymbol") ?? "sparkles"
        let motto = defaults?.string(forKey: "customCompanionMotto") ?? "Every small habit illuminates the cosmos."
        let colorSchemeRaw = defaults?.string(forKey: "customCompanionColorScheme") ?? CompanionColorScheme.galaxy.rawValue
        let appearance = defaults?.string(forKey: "customCompanionAppearance") ?? ""

        return CustomCharacterData(
            name: name,
            speciesTitle: species,
            iconSymbol: symbol,
            motto: motto,
            colorScheme: CompanionColorScheme(rawValue: colorSchemeRaw) ?? .galaxy,
            appearance: appearance
        )
    }

    func save(character: CustomCharacterData) {
        defaults?.set(character.name, forKey: "customCompanionName")
        defaults?.set(character.speciesTitle, forKey: "customCompanionSpecies")
        defaults?.set(character.iconSymbol, forKey: "customCompanionSymbol")
        defaults?.set(character.motto, forKey: "customCompanionMotto")
        defaults?.set(character.colorSchemeRaw, forKey: "customCompanionColorScheme")
        defaults?.set(character.appearance, forKey: "customCompanionAppearance")
    }

    /// The saved artwork, or nil if the companion has none.
    func loadArtwork() -> CompanionArtwork? {
        var poses: [CompanionMood: UIImage] = [:]
        for mood in CompanionMood.allCases {
            poses[mood] = CustomAvatarStore.loadAvatarImage(for: mood)
        }
        return poses.isEmpty ? nil : CompanionArtwork(poses: poses, isCutout: CustomAvatarStore.isCutout)
    }

    /// The calm pose, used wherever a single picture of the companion is shown.
    func loadCustomImage() -> UIImage? {
        CustomAvatarStore.loadAvatarImage(for: .content)
    }

    func saveArtwork(_ artwork: CompanionArtwork) {
        for mood in CompanionMood.allCases {
            guard let data = artwork.pose(for: mood)?.pngData(),
                  let url = CustomAvatarStore.fileURL(named: CustomAvatarStore.fileName(for: mood)) else { continue }
            try? data.write(to: url, options: .atomic)
        }
        removeFile(named: CustomAvatarStore.legacyFileName)
        defaults?.set(artwork.isCutout, forKey: CustomAvatarStore.cutoutKey)
        defaults?.set(true, forKey: "customCompanionHasAvatarImage")
        defaults?.set(Date().timeIntervalSince1970, forKey: CustomAvatarStore.timestampKey)
    }

    func deleteArtwork() {
        for mood in CompanionMood.allCases {
            removeFile(named: CustomAvatarStore.fileName(for: mood))
        }
        removeFile(named: CustomAvatarStore.legacyFileName)
        defaults?.set(false, forKey: CustomAvatarStore.cutoutKey)
        defaults?.set(false, forKey: "customCompanionHasAvatarImage")
        defaults?.set(Date().timeIntervalSince1970, forKey: CustomAvatarStore.timestampKey)
    }

    /// Companions made before mood artwork were saved as one picture with a background.
    /// Lift the character out once so it gets the same cut-out, animated look as new ones.
    func upgradeLegacyAvatarIfNeeded() async {
        guard defaults?.bool(forKey: legacyUpgradeKey) != true,
              let url = CustomAvatarStore.fileURL(named: CustomAvatarStore.legacyFileName),
              let image = UIImage(contentsOfFile: url.path)?.cgImage else { return }
        defaults?.set(true, forKey: legacyUpgradeKey)

        guard let cutout = await CompanionCutout.liftSubjects(from: [image])?.first else { return }
        saveArtwork(CompanionArtwork(poses: [.content: UIImage(cgImage: cutout)], isCutout: true))
    }

    private func removeFile(named name: String) {
        guard let url = CustomAvatarStore.fileURL(named: name) else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
