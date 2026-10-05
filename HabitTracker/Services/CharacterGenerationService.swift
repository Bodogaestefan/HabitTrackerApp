import Combine
import Foundation
#if canImport(FoundationModels)
import FoundationModels

/// Fields are generated in order, so the subject is pinned down first and everything after it builds on it.
@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
@Generable(description: "A companion character for a habit-tracking app, designed from the user's description")
struct AICharacterProfile: Sendable {
    @Guide(description: "Exactly what the character is, using the user's own words for it, 1 to 4 words, e.g. snake plant, toaster, red panda, dragon fruit. Never swap it for a different thing.")
    var subject: String

    @Guide(description: "20 to 35 words listing only permanent, drawable features, starting with the subject: body shape, 2 or 3 main colors, markings, and accessories from the description, ending with its face: big round eyes, eyebrows and a small mouth. No expression or emotion words (smiling, happy, sad, grumpy), no pose, action or background.")
    var appearance: String

    @Guide(description: "Two or three words in Title Case naming this kind of character; it must contain the subject or a close synonym, e.g. Sleepy Snake Plant, Jazz Cactus")
    var speciesTitle: String

    @Guide(description: "The name the user gave, spelled exactly as written including accents, if they gave one; otherwise one or two playful words that fit the subject. Avoid generic names like Buddy or Pal.")
    var name: String

    @Guide(description: "Under 12 words, said by the companion to the user (you), warmly encouraging daily consistency. Never include the companion's own name. Never guilt-tripping or sarcastic.")
    var motto: String
}
#endif

/// Designs the companion (subject, look, species, name and motto) from the user's description
/// with the on-device Apple Intelligence model.
@MainActor
final class CharacterGenerationService: ObservableObject {
    static let shared = CharacterGenerationService()

    @Published private(set) var isGenerating = false
    /// Set when the language model couldn't design the companion and the offline designer was used instead.
    @Published private(set) var fallbackNote: String?

    static let suggestedPrompts: [String] = [
        "A mystical celestial dragon that breathes starlight",
        "A sleepy snake plant in a tiny clay pot",
        "A cyberpunk neon fox with electric agility",
        "A friendly retro robot fueled by daily routines",
        "A grumpy cactus who secretly loves hugs",
        "A swift thunder kitten with endless morning energy",
        "A cheerful toast slice with jam sneakers",
        "A golden sun lion celebrating every victory"
    ]

    private init() {}

    func generateCharacter(from prompt: String) async -> CustomCharacterData {
        isGenerating = true
        fallbackNote = nil
        defer { isGenerating = false }

        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectivePrompt = trimmedPrompt.isEmpty ? "A magical companion creature" : trimmedPrompt

        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, visionOS 26.0, *) {
            do {
                let session = LanguageModelSession {
                    """
                    You design the companion character for a habit-tracking app.

                    ## The companion
                    It lives on the user's home screen and is drawn three times with the same body and different \
                    faces: very happy (habits done), normal, and sad (habits skipped). So the design must:
                    - have a clear face on any subject, even a plant or an object: big eyes, eyebrows and a mouth;
                    - be easy to redraw identically: a simple, bold silhouette, 2 or 3 main colors and distinctive \
                    markings or accessories;
                    - carry no built-in expression, so each mood can be drawn on top of it. Personality goes in the \
                    name and motto, never in the appearance.

                    ## Accuracy rules, most important first
                    1. The character IS what the user describes: an animal, plant, object, food, creature, anything. \
                    A plant stays a plant and an object stays an object, brought to life with a face.
                    2. Read compound names as the thing they name: a snake plant is a potted plant, not a snake; \
                    dragon fruit is a fruit, not a dragon; a catfish is a fish, not a cat.
                    3. Keep every visual detail the user mentions (colors, markings, accessories) in the appearance. \
                    Invent only what is missing, and never replace the subject with something else.
                    4. If the user names the character, use that name exactly as written, including accents.
                    5. If a detail isn't family friendly, keep its spirit in a harmless, playful form instead of \
                    dropping it; for example, smoking becomes little puffs of white steam.

                    ## Style
                    Cute, warm and encouraging. Never a real person, a celebrity, or an existing character from \
                    games, films or brands.

                    ## Examples
                    Description: "a snake plant that smokes"
                    subject: snake plant
                    appearance: tall snake plant with stiff green-and-yellow striped leaves in a round white pot, \
                    little puffs of white steam above its leaves, big round eyes, thin dark eyebrows and a small mouth
                    speciesTitle: Steamy Snake Plant
                    name: Puff
                    motto: One small step today, one big bloom tomorrow.

                    Description: "a grumpy cactus who loves jazz, called Spike"
                    subject: cactus
                    appearance: short round green cactus with white spines in a terracotta pot, a pink flower on \
                    top and a tiny black beret, big round eyes, thick dark eyebrows and a small mouth
                    speciesTitle: Jazz Cactus
                    name: Spike
                    motto: Keep your rhythm, you've got this.
                    """
                }
                let query = "Design a companion from this description: \"\(effectivePrompt)\""
                let profile = try await session.respond(to: query, generating: AICharacterProfile.self).content
                let name = profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
                return CustomCharacterData(
                    name: name,
                    speciesTitle: Self.titleCased(profile.speciesTitle),
                    subject: profile.subject.trimmingCharacters(in: .whitespacesAndNewlines),
                    motto: Self.motto(profile.motto, withoutName: name),
                    appearance: Self.withoutExpressions(profile.appearance)
                )
            } catch let error as LanguageModelSession.GenerationError {
                print("Character design with Apple Intelligence failed, using the offline designer: \(error)")
                if case .guardrailViolation = error {
                    fallbackNote = "Apple Intelligence wouldn't design from that description, so the companion was made straight from your words. Rephrasing sensitive details may give a better result."
                } else {
                    fallbackNote = "Apple Intelligence couldn't design this companion, so it was made straight from your words."
                }
            } catch {
                print("Character design with Apple Intelligence failed, using the offline designer: \(error)")
                fallbackNote = "Apple Intelligence couldn't design this companion, so it was made straight from your words."
            }
        }
        #endif

        return Self.offlineCharacter(from: effectivePrompt)
    }

    /// Used when the on-device language model isn't available. It keeps the user's own words as the
    /// subject and look rather than guessing from keywords, which mistook things like "dragon fruit" for a dragon.
    private static func offlineCharacter(from prompt: String) -> CustomCharacterData {
        let description = String(removingEmoji(from: prompt).prefix(200))
        let names = ["Lumi", "Pip", "Mochi", "Kiko", "Nova", "Zephyr", "Echo", "Juniper"]
        let seed = description.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return CustomCharacterData(
            name: names[seed % names.count],
            speciesTitle: "Habit Companion",
            subject: description,
            motto: "Small daily actions build lifelong greatness.",
            appearance: withoutExpressions(description)
        )
    }

    /// Removes expression and emotion words from a description of the look. Anything like "smiling" there
    /// would be drawn into every pose and fight the mood, so moods are added only when drawing.
    static func withoutExpressions(_ text: String) -> String {
        let words = "smiling|smiles?|smiley|grinning|grins?|happy|cheerful|joyful|laughing|sad|grumpy|angry|crying|frowning|frowns?"
        var result = text.replacingOccurrences(of: "\\b(\(words))\\b", with: "", options: [.regularExpression, .caseInsensitive])
        result = result.replacingOccurrences(of: "\\s*,(\\s*,)+", with: ",", options: .regularExpression)
        result = result.replacingOccurrences(of: "\\s{2,}", with: " ", options: .regularExpression)
        return result.trimmingCharacters(in: CharacterSet(charactersIn: " ,").union(.whitespacesAndNewlines))
    }

    /// The motto is meant for the user, so drop the companion addressing itself ("Keep going, Pip!").
    private static func motto(_ motto: String, withoutName name: String) -> String {
        var result = motto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return result }
        for pattern in [", \(name)", "\(name), ", " \(name)"] {
            result = result.replacingOccurrences(of: pattern, with: "")
        }
        return result.prefix(1).uppercased() + result.dropFirst()
    }

    private static func titleCased(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: " ")
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
            .joined(separator: " ")
    }

    private static func removingEmoji(from text: String) -> String {
        let scalars = text.unicodeScalars.filter { scalar in
            scalar.isASCII || !(scalar.properties.isEmoji || scalar.properties.isVariationSelector || scalar.value == 0x200D)
        }
        return String(String.UnicodeScalarView(scalars)).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
