import Combine
import Foundation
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

    @Guide(description: "Under 12 words, spoken by the companion, warmly encouraging daily consistency. Never guilt-tripping or sarcastic.")
    var motto: String
}
#endif

/// Designs the companion (name, species, look and motto) from the user's description
/// with the on-device Apple Intelligence model.
@MainActor
final class CharacterGenerationService: ObservableObject {
    static let shared = CharacterGenerationService()

    @Published private(set) var isGenerating = false

    static let suggestedPrompts: [String] = [
        "A mystical celestial dragon that breathes starlight",
        "A cyberpunk neon fox with electric agility",
        "A wise arcane owl who studies ancient habit scrolls",
        "A friendly retro robot fueled by daily routines",
        "A gentle sakura blossom spirit",
        "A swift thunder kitten with endless morning energy",
        "An ocean guardian of deep focus",
        "A golden sun lion celebrating every victory"
    ]

    private init() {}

    func generateCharacter(from prompt: String) async -> CustomCharacterData {
        isGenerating = true
        defer { isGenerating = false }

        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectivePrompt = trimmedPrompt.isEmpty ? "A magical companion creature" : trimmedPrompt

        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, visionOS 26.0, *) {
            do {
                let session = LanguageModelSession {
                    """
                    You are the character designer for a habit-tracking app. Each user gets one companion that lives \
                    on their home screen: it cheers when they complete habits and turns a little sad when they skip \
                    them, so it has to work as a very happy, a normal and a sad version of itself.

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
                let profile = try await session.respond(to: query, generating: AICharacterProfile.self).content
                return CustomCharacterData(
                    name: profile.name.trimmingCharacters(in: .whitespacesAndNewlines),
                    speciesTitle: profile.speciesTitle.trimmingCharacters(in: .whitespacesAndNewlines),
                    motto: profile.motto.trimmingCharacters(in: .whitespacesAndNewlines),
                    appearance: profile.appearance.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            } catch {
                print("Character design with Apple Intelligence failed, using the offline designer: \(error)")
            }
        }
        #endif

        return Self.offlineCharacter(from: effectivePrompt)
    }

    /// Keyword-matched presets, used when the on-device language model isn't available.
    private static let presets: [(keywords: [String], name: String, species: String, motto: String)] = [
        (["dragon", "drake", "wyrm"], "Astra", "Cosmic Dragon", "Breathe fire into your daily routines!"),
        (["fox", "kitsune"], "Kitsune", "Mystic Fox", "Quick on the paws, steady toward the goal."),
        (["owl", "wise", "wizard", "magic"], "Archimedes", "Arcane Sage Owl", "Knowledge grows with every completed quest."),
        (["robot", "bot", "mech", "cyber"], "Byte", "Retro Bot", "Daily streak subroutine: running."),
        (["cat", "kitten"], "Mochi", "Starlight Kitten", "One small step, one giant purr."),
        (["dog", "pup", "wolf"], "Apollo", "Loyal Sunhound", "Always by your side on the journey."),
        (["flower", "sakura", "plant", "tree", "forest"], "Petal", "Blossom Spirit", "Bloom steadily, every single day."),
        (["sea", "ocean", "water", "whale", "fish"], "Triton", "Ocean Guardian", "Flow calmly through today's priorities."),
        (["lion", "sun", "solar", "gold"], "Solstice", "Sun Lion", "Radiate brilliance and conquer your goals."),
        (["ice", "frost", "snow", "polar"], "Frosty", "Glacier Sprite", "Cool, calm and unstoppable."),
        (["star", "space", "astral", "moon"], "Celeste", "Starlight Wisp", "Shine bright, even on the dark days.")
    ]

    private static func offlineCharacter(from prompt: String) -> CustomCharacterData {
        let lower = prompt.lowercased()
        let preset = presets.first { $0.keywords.contains(where: lower.contains) }
            ?? (keywords: [], name: "Lumi", species: "Aether Sprite", motto: "Small daily actions build lifelong greatness.")
        return CustomCharacterData(
            name: preset.name,
            speciesTitle: preset.species,
            motto: preset.motto,
            // Without the language model, the user's own words are the best description of the look.
            appearance: String(removingEmoji(from: prompt).prefix(200))
        )
    }

    private static func removingEmoji(from text: String) -> String {
        let scalars = text.unicodeScalars.filter { scalar in
            scalar.isASCII || !(scalar.properties.isEmoji || scalar.properties.isVariationSelector || scalar.value == 0x200D)
        }
        return String(String.UnicodeScalarView(scalars)).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
