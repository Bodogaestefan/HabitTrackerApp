import SwiftUI
import UIKit

struct CustomCharacterData: Codable, Equatable, Sendable {
    var name: String
    var speciesTitle: String
    var iconSymbol: String
    var motto: String
    var colorSchemeRaw: String

    var colorScheme: CompanionColorScheme {
        get { CompanionColorScheme(rawValue: colorSchemeRaw) ?? .galaxy }
        set { colorSchemeRaw = newValue.rawValue }
    }

    init(
        name: String = "Nova",
        speciesTitle: String = "Cosmic Drake",
        iconSymbol: String = "sparkles",
        motto: String = "Every small habit illuminates the cosmos.",
        colorScheme: CompanionColorScheme = .galaxy
    ) {
        self.name = name
        self.speciesTitle = speciesTitle
        self.iconSymbol = iconSymbol
        self.motto = motto
        self.colorSchemeRaw = colorScheme.rawValue
    }
}

final class CustomCharacterManager: @unchecked Sendable {
    static let shared = CustomCharacterManager()

    private let defaults = UserDefaults(suiteName: SharedModelContainer.appGroupID)
    private let avatarFileName = "custom_companion_avatar.png"
    private var cachedImage: UIImage? = nil

    private init() {
        cachedImage = loadFromDisk()
    }

    private var sharedContainerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedModelContainer.appGroupID)
    }

    var avatarTimestamp: Double {
        defaults?.double(forKey: "customCompanionAvatarTimestamp") ?? 0
    }

    func loadCustomCharacter() -> CustomCharacterData {
        let name = defaults?.string(forKey: "customCompanionName") ?? "Nova"
        let species = defaults?.string(forKey: "customCompanionSpecies") ?? "Cosmic Drake"
        let symbol = defaults?.string(forKey: "customCompanionSymbol") ?? "sparkles"
        let motto = defaults?.string(forKey: "customCompanionMotto") ?? "Every small habit illuminates the cosmos."
        let colorSchemeRaw = defaults?.string(forKey: "customCompanionColorScheme") ?? CompanionColorScheme.galaxy.rawValue

        return CustomCharacterData(
            name: name,
            speciesTitle: species,
            iconSymbol: symbol,
            motto: motto,
            colorScheme: CompanionColorScheme(rawValue: colorSchemeRaw) ?? .galaxy
        )
    }

    func save(character: CustomCharacterData, newImage: UIImage? = nil) {
        defaults?.set(character.name, forKey: "customCompanionName")
        defaults?.set(character.speciesTitle, forKey: "customCompanionSpecies")
        defaults?.set(character.iconSymbol, forKey: "customCompanionSymbol")
        defaults?.set(character.motto, forKey: "customCompanionMotto")
        defaults?.set(character.colorSchemeRaw, forKey: "customCompanionColorScheme")

        if let image = newImage {
            saveCustomImage(image)
        }
    }

    func saveCustomImage(_ image: UIImage) {
        cachedImage = image
        guard let containerURL = sharedContainerURL else { return }
        let fileURL = containerURL.appendingPathComponent(avatarFileName)
        if let data = image.pngData() {
            try? data.write(to: fileURL)
            let now = Date().timeIntervalSince1970
            defaults?.set(now, forKey: "customCompanionAvatarTimestamp")
            defaults?.set(true, forKey: "customCompanionHasAvatarImage")
        }
    }

    func loadCustomImage() -> UIImage? {
        if let cached = cachedImage {
            return cached
        }
        let diskImage = loadFromDisk()
        cachedImage = diskImage
        return diskImage
    }

    private func loadFromDisk() -> UIImage? {
        guard let containerURL = sharedContainerURL else { return nil }
        let fileURL = containerURL.appendingPathComponent(avatarFileName)
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL),
              let image = UIImage(data: data) else {
            return nil
        }
        return image
    }

    func deleteCustomImage() {
        cachedImage = nil
        guard let containerURL = sharedContainerURL else { return }
        let fileURL = containerURL.appendingPathComponent(avatarFileName)
        try? FileManager.default.removeItem(at: fileURL)
        defaults?.set(Date().timeIntervalSince1970, forKey: "customCompanionAvatarTimestamp")
        defaults?.set(false, forKey: "customCompanionHasAvatarImage")
    }

    var hasCustomAvatarImage: Bool {
        defaults?.bool(forKey: "customCompanionHasAvatarImage") ?? false
    }

    var currentMotto: String? {
        defaults?.string(forKey: "customCompanionMotto")
    }
}
