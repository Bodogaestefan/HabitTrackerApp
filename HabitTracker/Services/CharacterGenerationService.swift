import Foundation
import SwiftUI
import UIKit
import Combine
#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
@Generable(description: "A companion character for a habit-tracking app, designed from the user's description")
struct AICharacterProfile: Sendable {
    @Guide(description: "One or two words, playful and easy to say. Avoid generic names like Buddy or Pal.")
    var name: String

    @Guide(description: "Two or three words in Title Case naming the species or archetype, e.g. Starlight Kitten, Cyber Fox, Meadow Bunny")
    var speciesTitle: String

    @Guide(description: "What an illustrator needs to draw it, 15 to 30 words: body shape, main colors, and one or two signature features or accessories. Describe the look only: no mood, pose, action or background.")
    var appearance: String

    @Guide(description: "A standard SF Symbol name that matches the species, such as: sparkles, flame.fill, bolt.fill, moon.stars.fill, sun.max.fill, leaf.fill, wand.and.stars, heart.fill, star.fill, crown.fill, drop.fill, pawprint.fill, feather, bird.fill, hare.fill, tortoise.fill, fish.fill, cat.fill, dog.fill, ladybug.fill, tree.fill, snowflake, shield.fill, atom")
    var iconSymbol: String

    @Guide(description: "Under 12 words, spoken by the companion, warmly encouraging daily consistency. Never guilt-tripping or sarcastic.")
    var motto: String

    @Guide(description: "The aura palette closest to the character's main colors", .anyOf(["classic", "sunset", "ocean", "forest", "berry", "galaxy", "molten", "glacier", "golden", "prismatic"]))
    var colorSchemeName: String
}
#endif

@MainActor
final class CharacterGenerationService: ObservableObject {
    static let shared = CharacterGenerationService()

    @Published var isGenerating: Bool = false
    @Published var errorMessage: String? = nil

    static let suggestedPrompts: [String] = [
        "🐉 A mystical celestial dragon that breathes starlight",
        "🦊 A cyberpunk neon fox with electric agility",
        "🧙‍♂️ A wise arcane owl who studies ancient habit scrolls",
        "🤖 A friendly retro robot fueled by daily routines",
        "🌸 A gentle sakura blossom spirit bringing inner peace",
        "⚡️ A swift thunder kitten with infinite morning energy",
        "🌊 An oceanic sea guardian of deep focus",
        "🦁 A golden sun lion celebrating every victory"
    ]

    static let popularSymbols: [String] = [
        "sparkles", "flame.fill", "bolt.fill", "moon.stars.fill",
        "sun.max.fill", "leaf.fill", "wand.and.stars", "heart.fill",
        "star.fill", "crown.fill", "shield.fill", "pawprint.fill",
        "feather", "drop.fill", "globe.americas.fill", "atom",
        "cat.fill", "dog.fill", "bird.fill", "fish.fill",
        "tortoise.fill", "hare.fill", "ladybug.fill", "tree.fill"
    ]

    private init() {}

    func generateCharacter(from prompt: String) async -> CustomCharacterData {
        isGenerating = true
        errorMessage = nil
        defer { isGenerating = false }

        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectivePrompt = trimmedPrompt.isEmpty ? "A magical companion creature" : trimmedPrompt

        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, visionOS 26.0, *) {
            do {
                let session = LanguageModelSession {
                    """
                    You are the character designer for a habit-tracking app. Each user gets one companion that lives \
                    on their home screen: it cheers when they complete habits and turns sleepy and a little sad when \
                    they skip them, so it has to work as a happy, a calm and a sad version of itself.

                    Design rules:
                    - Cute, friendly and expressive, with big readable eyes and a simple, bold silhouette that is \
                    still recognizable at small sizes.
                    - Always a creature, animal, spirit or robot. Never a real person, a celebrity, or an existing \
                    character from games, films or brands.
                    - Stay faithful to the user's description: keep every species, color and detail they mention, \
                    and invent the rest so it fits.
                    - Keep the tone warm and encouraging.
                    """
                }
                let query = "Design a companion from this description: \"\(effectivePrompt)\""
                let response = try await session.respond(to: query, generating: AICharacterProfile.self)
                let profile = response.content

                let scheme = CompanionColorScheme(rawValue: profile.colorSchemeName.lowercased()) ?? pickFallbackScheme(for: effectivePrompt)
                let symbol = sanitizeSymbol(profile.iconSymbol, fallbackPrompt: effectivePrompt)
                return CustomCharacterData(
                    name: profile.name.trimmingCharacters(in: .whitespacesAndNewlines),
                    speciesTitle: profile.speciesTitle.trimmingCharacters(in: .whitespacesAndNewlines),
                    iconSymbol: symbol,
                    motto: profile.motto.trimmingCharacters(in: .whitespacesAndNewlines),
                    colorScheme: scheme,
                    appearance: profile.appearance.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            } catch {
                print("FoundationModels generation note: \(error.localizedDescription). Using dynamic generator fallback.")
            }
        }
        #endif

        return generateDynamicCharacter(from: effectivePrompt)
    }

    private func sanitizeSymbol(_ symbol: String, fallbackPrompt: String) -> String {
        let cleaned = symbol.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if UIImage(systemName: cleaned) != nil {
            return cleaned
        }
        return pickFallbackSymbol(for: fallbackPrompt)
    }

    private func generateDynamicCharacter(from prompt: String) -> CustomCharacterData {
        let lower = prompt.lowercased()

        var name = "Nova"
        var speciesTitle = "Cosmic Drake"
        var symbol = "sparkles"
        var motto = "Every step creates a new constellation of habits."
        var scheme: CompanionColorScheme = .galaxy

        if lower.contains("dragon") || lower.contains("drake") || lower.contains("wyrm") {
            name = lower.contains("fire") || lower.contains("flame") ? "Ignis" : "Astra"
            speciesTitle = lower.contains("fire") ? "Flame Wyrm" : "Cosmic Dragon"
            symbol = "flame.fill"
            motto = "Breathe fire into your daily routines!"
            scheme = lower.contains("fire") ? .molten : .galaxy
        } else if lower.contains("fox") || lower.contains("kitsune") {
            name = lower.contains("cyber") ? "Kitsune-9" : "Vulpix"
            speciesTitle = lower.contains("cyber") ? "Cyberpunk Fox" : "Mystic Fox"
            symbol = "bolt.fill"
            motto = "Quick on the paws, relentless toward the goal."
            scheme = lower.contains("cyber") ? .prismatic : .sunset
        } else if lower.contains("owl") || lower.contains("wise") || lower.contains("magic") || lower.contains("wizard") {
            name = "Archimedes"
            speciesTitle = "Arcane Sage Owl"
            symbol = "wand.and.stars"
            motto = "Knowledge grows with every completed quest."
            scheme = .galaxy
        } else if lower.contains("robot") || lower.contains("bot") || lower.contains("cyber") || lower.contains("mech") {
            name = "Byte"
            speciesTitle = "Retro Automation Bot"
            symbol = "atom"
            motto = "System optimal: 100% daily streak subroutine running."
            scheme = .prismatic
        } else if lower.contains("cat") || lower.contains("kitten") || lower.contains("feline") {
            name = "Mochi"
            speciesTitle = "Starlight Kitten"
            symbol = "cat.fill"
            motto = "One small step, one giant purr of achievement."
            scheme = .berry
        } else if lower.contains("dog") || lower.contains("pup") || lower.contains("wolf") {
            name = "Apollo"
            speciesTitle = "Loyal Sunhound"
            symbol = "dog.fill"
            motto = "Always by your side on the journey to mastery!"
            scheme = .golden
        } else if lower.contains("flower") || lower.contains("sakura") || lower.contains("plant") || lower.contains("tree") || lower.contains("forest") {
            name = "Petal"
            speciesTitle = "Sakura Guardian Spirit"
            symbol = "leaf.fill"
            motto = "Bloom steadily every single day."
            scheme = .forest
        } else if lower.contains("sea") || lower.contains("ocean") || lower.contains("water") || lower.contains("whale") || lower.contains("fish") {
            name = "Triton"
            speciesTitle = "Ocean Deep Sentinel"
            symbol = "drop.fill"
            motto = "Flow effortlessly through today's priorities."
            scheme = .ocean
        } else if lower.contains("lion") || lower.contains("sun") || lower.contains("solar") || lower.contains("gold") {
            name = "Solstice"
            speciesTitle = "Solar Luminary"
            symbol = "sun.max.fill"
            motto = "Radiate brilliance and conquer your goals."
            scheme = .golden
        } else if lower.contains("ice") || lower.contains("frost") || lower.contains("snow") || lower.contains("polar") {
            name = "Frosty"
            speciesTitle = "Glacier Sprite"
            symbol = "snowflake"
            motto = "Cool, calm, and unstoppable."
            scheme = .glacier
        } else if lower.contains("knight") || lower.contains("warrior") || lower.contains("shield") || lower.contains("hero") {
            name = "Valiant"
            speciesTitle = "Iron Vanguard"
            symbol = "shield.fill"
            motto = "Stand firm, progress daily, and defend your habits!"
            scheme = .molten
        } else if lower.contains("star") || lower.contains("space") || lower.contains("astral") || lower.contains("moon") {
            name = "Celeste"
            speciesTitle = "Starlight Wisp"
            symbol = "moon.stars.fill"
            motto = "Shine bright even in the darkest hours."
            scheme = .galaxy
        } else {
            let names = ["Zenon", "Echo", "Aura", "Kiko", "Orion", "Pip", "Zephyr", "Lumi"]
            let titles = ["Spiritual Guide", "Chrono Guardian", "Elemental Companion", "Aether Sprite", "Habit Dynamo"]
            let symbols = ["sparkles", "star.fill", "crown.fill", "heart.fill", "wand.and.stars"]
            let mottos = [
                "Small daily actions build lifelong greatness.",
                "Today is another victory in the making!",
                "Consistency is the secret to magic.",
                "Keep building the future one habit at a time."
            ]
            let schemes: [CompanionColorScheme] = [.prismatic, .galaxy, .sunset, .ocean, .berry, .golden]

            let hash = abs(prompt.hashValue)
            name = names[hash % names.count]
            speciesTitle = titles[(hash / names.count) % titles.count]
            symbol = symbols[(hash / (names.count * titles.count)) % symbols.count]
            motto = mottos[(hash / (names.count * titles.count * symbols.count)) % mottos.count]
            scheme = schemes[hash % schemes.count]
        }

        return CustomCharacterData(
            name: name,
            speciesTitle: speciesTitle,
            iconSymbol: symbol,
            motto: motto,
            colorScheme: scheme,
            // Without the language model, the user's own words are the best description of the look.
            appearance: String(Self.removingEmoji(from: prompt).prefix(200))
        )
    }

    private static func removingEmoji(from text: String) -> String {
        let scalars = text.unicodeScalars.filter { scalar in
            scalar.isASCII || !(scalar.properties.isEmoji || scalar.properties.isVariationSelector || scalar.value == 0x200D)
        }
        return String(String.UnicodeScalarView(scalars)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func pickFallbackScheme(for prompt: String) -> CompanionColorScheme {
        let lower = prompt.lowercased()
        if lower.contains("ocean") || lower.contains("water") || lower.contains("ice") { return .ocean }
        if lower.contains("fire") || lower.contains("flame") || lower.contains("lava") { return .molten }
        if lower.contains("forest") || lower.contains("plant") || lower.contains("leaf") { return .forest }
        if lower.contains("sunset") || lower.contains("warm") { return .sunset }
        if lower.contains("gold") || lower.contains("sun") { return .golden }
        if lower.contains("berry") || lower.contains("pink") { return .berry }
        if lower.contains("cyber") || lower.contains("neon") || lower.contains("rainbow") { return .prismatic }
        return .galaxy
    }

    private func pickFallbackSymbol(for prompt: String) -> String {
        let lower = prompt.lowercased()
        if lower.contains("dragon") || lower.contains("fire") { return "flame.fill" }
        if lower.contains("fox") || lower.contains("cyber") { return "bolt.fill" }
        if lower.contains("star") || lower.contains("space") { return "moon.stars.fill" }
        if lower.contains("tree") || lower.contains("flower") || lower.contains("leaf") { return "leaf.fill" }
        if lower.contains("sun") || lower.contains("lion") { return "sun.max.fill" }
        if lower.contains("magic") || lower.contains("wizard") { return "wand.and.stars" }
        if lower.contains("robot") { return "atom" }
        if lower.contains("water") || lower.contains("ocean") { return "drop.fill" }
        if lower.contains("shield") || lower.contains("knight") { return "shield.fill" }
        return "sparkles"
    }
}
