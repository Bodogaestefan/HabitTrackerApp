import SwiftUI
import UIKit

public struct CustomCharacterData: Codable, Equatable, Sendable {
    public var name: String
    public var speciesTitle: String
    public var iconSymbol: String
    public var motto: String
    public var colorSchemeRaw: String

    public var colorScheme: CompanionColorScheme {
        get { CompanionColorScheme(rawValue: colorSchemeRaw) ?? .galaxy }
        set { colorSchemeRaw = newValue.rawValue }
    }

    public init(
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

public final class CustomCharacterManager: @unchecked Sendable {
    public static let shared = CustomCharacterManager()

    private let defaults = UserDefaults(suiteName: SharedModelContainer.appGroupID)
    private let avatarFileName = "custom_companion_avatar.png"

    private init() {}

    private var sharedContainerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedModelContainer.appGroupID)
    }

    public func loadCustomCharacter() -> CustomCharacterData {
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

    public func save(character: CustomCharacterData, newImage: UIImage? = nil) {
        defaults?.set(character.name, forKey: "customCompanionName")
        defaults?.set(character.speciesTitle, forKey: "customCompanionSpecies")
        defaults?.set(character.iconSymbol, forKey: "customCompanionSymbol")
        defaults?.set(character.motto, forKey: "customCompanionMotto")
        defaults?.set(character.colorSchemeRaw, forKey: "customCompanionColorScheme")

        if let image = newImage {
            saveCustomImage(image)
        }
    }

    public func saveCustomImage(_ image: UIImage) {
        guard let containerURL = sharedContainerURL else { return }
        let fileURL = containerURL.appendingPathComponent(avatarFileName)
        if let data = image.pngData() {
            try? data.write(to: fileURL)
            defaults?.set(true, forKey: "customCompanionHasAvatarImage")
        }
    }

    public func loadCustomImage() -> UIImage? {
        guard let containerURL = sharedContainerURL else { return nil }
        let fileURL = containerURL.appendingPathComponent(avatarFileName)
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL),
              let image = UIImage(data: data) else {
            return nil
        }
        return image
    }

    public func deleteCustomImage() {
        guard let containerURL = sharedContainerURL else { return }
        let fileURL = containerURL.appendingPathComponent(avatarFileName)
        try? FileManager.default.removeItem(at: fileURL)
        defaults?.set(false, forKey: "customCompanionHasAvatarImage")
    }

    public var hasCustomAvatarImage: Bool {
        defaults?.bool(forKey: "customCompanionHasAvatarImage") ?? false
    }

    public var currentMotto: String? {
        defaults?.string(forKey: "customCompanionMotto")
    }
}
