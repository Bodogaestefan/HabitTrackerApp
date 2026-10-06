import Combine
import CoreImage
import FoundationModels
import ImagePlayground
import OSLog
import SwiftUI
import UIKit
import Vision

/// Draws the companion in all three moods with Image Playground in the style chosen in Settings, in the background
/// (no Playground UI), then lifts the character off its background so it can be animated.
///
/// Image Playground leans toward friendly, smiling pictures and copies the expression of any reference image,
/// so mood poses follow an explicit plan (see `attemptPlan`) and, where the on-device model can see images
/// (iOS 27), every pose is checked by `PoseReviewer` and redrawn if the mood doesn't read.
private let log = Logger(subsystem: "com.bodo.HabitTracker", category: "Artwork")

@MainActor
final class CharacterArtworkService: ObservableObject {
    static let shared = CharacterArtworkService()

    enum Step: Equatable {
        case idle
        case drawing(CompanionMood, attempt: Int)
        case checking(CompanionMood)
        case bringingToLife

        var mood: CompanionMood? {
            switch self {
            case .drawing(let mood, _), .checking(let mood): return mood
            case .idle, .bringingToLife: return nil
            }
        }
    }

    @Published private(set) var step: Step = .idle

    /// The normal pose is drawn first; the other moods are drawn to match it.
    static let drawingOrder: [CompanionMood] = [.content, .energetic, .lazy]

    var isWorking: Bool { step != .idle }

    private init() {}

    /// Draws every mood pose. `onPose` receives each drawing as soon as it's made, before the cut-out step.
    /// `start` is a photo or sketch the user began with; it guides the normal pose, which the other moods follow.
    func drawArtwork(
        for character: CustomCharacterData,
        startingFrom start: CompanionReference? = nil,
        onPose: (CompanionMood, UIImage) -> Void
    ) async throws -> CompanionArtwork {
        defer { step = .idle }
        let choice = AppSettings.shared.imageStyle
        let renderer = try await PlaygroundRenderer(preferring: choice)
        var reviewer = AppSettings.shared.checksPoses ? PoseReviewer.makeIfAvailable() : nil

        var drawn: [CompanionMood: CGImage] = [:]
        var missingMoods: Set<CompanionMood> = []
        var weakMoods: Set<CompanionMood> = []
        for mood in Self.drawingOrder {
            try Task.checkCancellation()
            let reference = drawn[.content]
            do {
                let pose = try await drawPose(mood, of: character, reference: reference, start: mood == .content ? start : nil,
                                              renderer: renderer, reviewer: &reviewer, onPose: onPose)
                drawn[mood] = pose.image
                onPose(mood, UIImage(cgImage: pose.image))
                if !pose.confirmed {
                    weakMoods.insert(mood)
                }
            } catch let error where reference != nil && !Self.isCancellation(error) {
                // The normal pose stands in for a mood that couldn't be drawn at all.
                log.error("Companion \(mood.rawValue, privacy: .public) pose failed: \(String(describing: error), privacy: .public)")
                missingMoods.insert(mood)
            }
        }

        step = .bringingToLife
        var artwork = await Self.assemble(drawn)
        artwork.missingMoods = missingMoods
        artwork.unconfirmedMoods = weakMoods
        if renderer.usesFallbackStyle {
            artwork.styleNote = "\(choice.title) isn't available on this iPhone, so another style was used."
        }
        return artwork
    }

    /// Turns drawn poses into companion artwork: lifts the character off the background when possible,
    /// cropping every pose to the same frame. Also used for poses created in the Image Playground sheet.
    static func assemble(_ drawn: [CompanionMood: CGImage]) async -> CompanionArtwork {
        let moods = Array(drawn.keys)
        if let cutouts = await CompanionCutout.liftSubjects(from: moods.compactMap { drawn[$0] }) {
            let poses = Dictionary(uniqueKeysWithValues: zip(moods, cutouts.map { UIImage(cgImage: $0) }))
            return CompanionArtwork(poses: poses, isCutout: true)
        }
        return CompanionArtwork(poses: drawn.mapValues { UIImage(cgImage: $0) }, isCutout: false)
    }

    /// How one pose is drawn.
    enum Attempt: Equatable {
        /// From the description alone. `strong` exaggerates the emotion.
        case fresh(strong: Bool)
        /// Redraws the normal pose with a new expression (iOS 27's edit mode), keeping the character identical.
        case edit
    }

    /// The order in which to try drawing a mood.
    ///
    /// A reference image keeps the character consistent but drags its expression along, so it's only used
    /// where it can be verified: with iOS 27's edit mode and the on-device check. Without the check, mood
    /// poses are drawn from the description, which reliably changes the expression.
    static func attemptPlan(for mood: CompanionMood, hasReference: Bool, canVerify: Bool) -> [Attempt] {
        guard mood != .content else {
            return canVerify ? [.fresh(strong: false), .fresh(strong: false)] : [.fresh(strong: false)]
        }
        guard canVerify else {
            return [.fresh(strong: true)]
        }
        let edit: [Attempt] = hasReference && PlaygroundRenderer.canEdit ? [.edit] : []
        return edit + [.fresh(strong: false), .fresh(strong: true)]
    }

    /// Draws one mood following `attemptPlan`, checking each attempt when possible.
    /// Returns the best attempt and whether the check confirmed it.
    private func drawPose(
        _ mood: CompanionMood,
        of character: CustomCharacterData,
        reference: CGImage?,
        start: CompanionReference?,
        renderer: PlaygroundRenderer,
        reviewer: inout PoseReviewer?,
        onPose: (CompanionMood, UIImage) -> Void
    ) async throws -> (image: CGImage, confirmed: Bool) {
        let plan = Self.attemptPlan(for: mood, hasReference: reference != nil, canVerify: reviewer != nil)
        var best: (image: CGImage, score: Int)?
        var lastError: Error?

        for (index, attempt) in plan.enumerated() {
            try Task.checkCancellation()
            step = .drawing(mood, attempt: index + 1)

            let image: CGImage
            do {
                switch attempt {
                case .edit:
                    image = try await renderer.draw(CompanionArtPrompt.editConcepts(for: character, mood: mood, reference: reference!), editing: true)
                case .fresh(let strong):
                    image = try await drawFresh(mood, of: character, strong: strong, start: start, renderer: renderer)
                }
            } catch where !Self.isCancellation(error) {
                log.error("Companion \(mood.rawValue, privacy: .public) attempt \(index + 1) failed: \(String(describing: error), privacy: .public)")
                lastError = error
                if !PlaygroundRenderer.isWorthRetrying(error) { throw error }
                continue
            }

            guard let checker = reviewer else {
                // Nothing can verify it; a drawing from the description is the best bet.
                if attempt == .edit { continue }
                return (image, true)
            }
            onPose(mood, UIImage(cgImage: image))
            step = .checking(mood)
            guard let review = await checker.review(image, subject: CompanionArtPrompt.subjectName(for: character), reference: reference) else {
                // The check isn't working; stop relying on it for the rest of this drawing.
                reviewer = nil
                if attempt == .edit { continue }
                return (image, true)
            }
            let verdict = review.judge(for: mood)
            log.info("Companion \(mood.rawValue, privacy: .public) attempt \(index + 1): \(review.description, privacy: .public) -> \(verdict.passes ? "pass" : "fail", privacy: .public)")
            if verdict.passes {
                return (image, true)
            }
            if verdict.score > (best?.score ?? -1) {
                best = (image, verdict.score)
            }
        }

        if let best {
            return (best.image, false)
        }
        throw lastError ?? CancellationError()
    }

    /// Draws a pose from the description, falling back to simpler requests when Image Playground rejects one.
    /// It sometimes fails on long or unusual combinations of concepts, so a failed request is retried
    /// as `.compact` and then `.minimal` before the attempt counts as failed.
    private func drawFresh(_ mood: CompanionMood, of character: CustomCharacterData, strong: Bool,
                           start: CompanionReference?, renderer: PlaygroundRenderer) async throws -> CGImage {
        var lastError: Error = CancellationError()
        for detail in CompanionArtPrompt.Detail.allCases {
            try Task.checkCancellation()
            do {
                // The user's photo or sketch leads; the simplest request drops it in case it's what was rejected.
                let starting = detail == .minimal ? [] : CompanionArtPrompt.startingConcepts(start)
                let concepts = starting + CompanionArtPrompt.concepts(for: character, mood: mood, strong: strong, detail: detail)
                let image = try await renderer.draw(concepts, editing: false)
                // A character cut off at the edge (an ear past the top, feet past the bottom) can't be fixed
                // afterwards, so ask once more for a drawing that fits.
                guard await CompanionCutout.isCutOffConcurrently(image) else { return image }
                log.info("Companion \(mood.rawValue, privacy: .public) drawing was cut off at the edge; drawing it again")
                let retry = try await renderer.draw(concepts, editing: false)
                return await CompanionCutout.isCutOffConcurrently(retry) ? image : retry
            } catch where PlaygroundRenderer.isWorthRetrying(error) {
                log.error("Companion \(mood.rawValue, privacy: .public) \(String(describing: detail), privacy: .public) request failed: \(String(describing: error), privacy: .public)")
                lastError = error
            }
        }
        throw lastError
    }

    private static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || PlaygroundRenderer.isCancellation(error)
    }

    /// Whether background drawing isn't available at all (as on iOS 27, which removed it).
    static func isUnsupported(_ error: Error) -> Bool {
        PlaygroundRenderer.isUnsupported(error)
    }

    /// A friendly explanation for a failed drawing, or nil if the user cancelled.
    static func message(for error: Error) -> String? {
        if isCancellation(error) { return nil }
        return PlaygroundRenderer.message(for: error)
    }
}

/// The hidden prompt behind every companion drawing.
///
/// Image Playground works from a handful of short concepts rather than one long prompt, so each concept
/// carries one idea: the emotion on the face, the body language, a mood prop, the subject, its look.
/// Guidelines followed here:
/// - Emotions are described as concrete, drawable features (mouth corners, eyebrows, tears, posture),
///   because abstract words like "sad" alone are usually ignored in favor of a friendly smile.
/// - Sadness gets a prop (a small rain cloud) because a prop survives even when the face comes out soft.
/// - Nothing is phrased as a negative ("not smiling"): image models tend to draw what is named.
enum CompanionArtPrompt {
    /// How much to put in a request. Image Playground occasionally rejects a request outright, so each
    /// level asks for less: the full prompt, then the look condensed by Image Playground itself, then just
    /// the subject and the mood.
    enum Detail: CaseIterable {
        case full, compact, minimal
    }

    /// Concepts for drawing a pose from the description alone.
    static func concepts(for character: CustomCharacterData, mood: CompanionMood, strong: Bool = false,
                         detail: Detail = .full) -> [ImagePlaygroundConcept] {
        let subject = subjectName(for: character)
        let expression = expression(for: mood, strong: strong)
        switch detail {
        case .full:
            return expression.map { .text($0) } + [
                .text("\(subject), whole body from head to feet, centered, facing the viewer, with empty space all around it"),
                .text(look(for: character))
            ]
        case .compact:
            // The face description is the most important part of the mood; the look is condensed for us.
            return Array(expression.prefix(2)).map { .text($0) } + [
                .text("\(subject), cute cartoon character, whole body from head to feet"),
                .extracted(from: look(for: character), title: subject)
            ]
        case .minimal:
            return [.text(subject), .text("cute cartoon character with a big expressive face"), .text(moodWord(for: mood))]
        }
    }

    /// The user's photo or sketch as an Image Playground concept.
    static func startingConcepts(_ start: CompanionReference?) -> [ImagePlaygroundConcept] {
        switch start {
        case .photo(let photo):
            return photo.cgImage.map { [.image($0)] } ?? []
        case .sketch(let drawing):
            return [.drawing(drawing)]
        case nil:
            return []
        }
    }

    /// Concepts for redrawing the normal pose with a new expression (iOS 27 edit mode). The instructions
    /// are imperative because they describe a change to the reference rather than a new picture.
    static func editConcepts(for character: CustomCharacterData, mood: CompanionMood, reference: CGImage) -> [ImagePlaygroundConcept] {
        [.image(reference)] + editInstructions(for: mood).map { .text($0) } + [.text("keep the same \(subjectName(for: character)), colors and markings")]
    }

    /// What the character is, e.g. "snake plant".
    static func subjectName(for character: CustomCharacterData) -> String {
        let subject = character.subject.trimmingCharacters(in: .whitespacesAndNewlines)
        return subject.isEmpty ? character.speciesTitle : subject
    }

    static func look(for character: CustomCharacterData) -> String {
        // Long concepts are a common reason for Image Playground to fail, so keep the description short.
        let words = character.appearance.split(whereSeparator: \.isWhitespace).prefix(30)
        let appearance = words.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,."))
        let look = appearance.isEmpty ? subjectName(for: character) : appearance
        // Eyebrows and a mouth are what carry an expression, so every character gets them;
        // "character" rather than "creature" keeps plants and objects from becoming animals.
        return "\(look), cute cartoon character with big expressive eyes, expressive eyebrows and a mouth, isolated on a plain white background"
    }

    static func expression(for mood: CompanionMood, strong: Bool) -> [String] {
        switch mood {
        case .energetic:
            return [
                strong ? "ecstatic, exaggerated cartoon joy, laughing out loud" : "overjoyed and laughing",
                "wide open-mouth smile, eyes squeezed shut with joy, eyebrows raised high, rosy cheeks",
                "jumping for joy with both arms raised high"
            ]
        case .content:
            return [
                "calm and content, relaxed face, small closed-mouth smile",
                "eyes open, looking straight at the viewer",
                "standing still, arms resting at its sides"
            ]
        case .lazy:
            return [
                strong ? "heartbroken, exaggerated cartoon sadness, crying" : "sad and gloomy",
                "deep frown with the corners of the mouth turned down, eyebrows tilted up in the middle, teary eyes looking down, a tear rolling down its cheek",
                "slumped shoulders, head hanging low, arms drooping",
                "a small grey rain cloud floating above its head"
            ]
        }
    }

    /// The mood in a few words, for the minimal request.
    static func moodWord(for mood: CompanionMood) -> String {
        switch mood {
        case .energetic: return "overjoyed, laughing, arms raised"
        case .content: return "calm, gentle smile"
        case .lazy: return "sad, frowning, teary eyes"
        }
    }

    static func editInstructions(for mood: CompanionMood) -> [String] {
        switch mood {
        case .energetic:
            return [
                "change its expression to overjoyed: laughing with a wide open-mouth smile, eyes squeezed shut with joy",
                "make it jump for joy with both arms raised high"
            ]
        case .content:
            return []
        case .lazy:
            return [
                "change its expression to sad: deep frown, eyebrows tilted up, teary eyes looking down, a tear on its cheek",
                "make it slump with its head hanging low",
                "add a small grey rain cloud above its head"
            ]
        }
    }
}

/// Uses the on-device Apple Intelligence model (iOS 27, which can see images) to check a drawing.
///
/// Small models asked "what emotion is this?" tend to answer with the emotion they expect, so the check
/// first has the model describe what is literally drawn (mouth, eyes, tears, posture) without being told the
/// intended mood, and the mood is then decided in code from that description.
struct PoseReviewer {
    struct Review: CustomStringConvertible {
        var seen: String
        var showsSubject: Bool
        var mouth: String
        var eyes: String
        var tears: Bool
        var posture: String
        var sameCharacter: Bool

        var description: String {
            "saw \"\(seen)\", subject \(showsSubject), mouth \(mouth), eyes \(eyes), tears \(tears), posture \(posture), same character \(sameCharacter)"
        }

        /// Whether the drawing reads as `mood`, and a score for picking the best attempt.
        func judge(for mood: CompanionMood) -> (passes: Bool, score: Int) {
            let bigSmile = mouth == PoseLabels.Mouth.bigSmile
            let smiling = bigSmile || mouth == PoseLabels.Mouth.smallSmile
            let joy = (bigSmile ? 2 : 0)
                + (eyes == PoseLabels.Eyes.joyful ? 1 : 0)
                + (posture == PoseLabels.Posture.cheering ? 1 : 0)
            let sorrow = ([PoseLabels.Mouth.frown, PoseLabels.Mouth.crying].contains(mouth) ? 2 : 0)
                + ([PoseLabels.Eyes.droopy, PoseLabels.Eyes.teary].contains(eyes) ? 1 : 0)
                + (tears ? 1 : 0)
                + (posture == PoseLabels.Posture.slumped ? 1 : 0)

            let matches: Bool
            let strength: Int
            switch mood {
            case .energetic:
                matches = joy >= 2 && sorrow == 0
                strength = joy
            case .content:
                matches = !bigSmile && sorrow == 0 && posture != PoseLabels.Posture.cheering
                strength = matches ? 3 : 0
            case .lazy:
                matches = sorrow >= 2 && !smiling
                strength = sorrow
            }
            let passes = showsSubject && sameCharacter && matches
            let score = (showsSubject ? 200 : 0) + (matches ? 100 : 0) + (sameCharacter ? 50 : 0) + strength * 10
            return (passes, score)
        }
    }

    /// Uses the larger Private Cloud Compute model when it's available, which judges faces more reliably.
    static func makeIfAvailable() -> PoseReviewer? {
        IntelligenceModel.isAvailable(for: .vision) ? PoseReviewer() : nil
    }

    func review(_ image: CGImage, subject: String, reference: CGImage?) async -> Review? {
        guard #available(iOS 27.0, *) else { return nil }
        do {
            return try await Self.describe(image, subject: subject, reference: reference)
        } catch {
            log.error("Companion pose check failed: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    @available(iOS 27.0, *)
    private static func describe(_ image: CGImage, subject: String, reference: CGImage?) async throws -> Review {
        let instructions = """
            You inspect drawings of a cartoon character and report exactly what is drawn, like a careful \
            witness. Describe only what you can see; never guess what the character is meant to feel.

            How to read a face:
            - Mouth: corners turned up is a smile; a wide open smile or laughter is a big smile; corners turned \
            down is a frown; a straight line is neutral.
            - Eyes: curved shut like upside-down U shapes means joy; half-closed, downcast or watery eyes are droopy \
            or teary.
            - Tears are visible drops on or under the eyes or cheeks.
            - A plant or object character still has a face and posture; read them the same way.
            """
        let verdict = try await IntelligenceModel.run(instructions: instructions, need: .vision) { session in
            try await session.respond(generating: PoseVerdict.self) {
                if let reference {
                    "Reference drawing of the character:"
                    Attachment(reference)
                }
                "Drawing to inspect:"
                Attachment(image)
                "The character is supposed to be: \(subject). Inspect the drawing."
            }.content
        }
        return Review(
            seen: verdict.seen,
            showsSubject: verdict.showsSubject,
            mouth: verdict.mouth,
            eyes: verdict.eyes,
            tears: verdict.tears,
            posture: verdict.posture,
            // The normal pose has nothing to compare against.
            sameCharacter: reference == nil || verdict.sameCharacterAsReference
        )
    }
}

/// The fixed answers the reviewer chooses from, shared by `PoseVerdict` and `PoseReviewer.Review.judge`.
private enum PoseLabels {
    enum Mouth {
        static let bigSmile = "wide open smile or laughing"
        static let smallSmile = "small smile"
        static let neutral = "closed, flat or neutral"
        static let frown = "frown or pout, corners turned down"
        static let crying = "open and crying or wailing"
    }

    enum Eyes {
        static let joyful = "squeezed shut with joy or sparkling"
        static let relaxed = "open and relaxed"
        static let droopy = "droopy, half-closed or looking down"
        static let teary = "teary or crying"
    }

    enum Posture {
        static let cheering = "jumping or arms raised"
        static let relaxed = "standing or sitting relaxed"
        static let slumped = "slumped, hunched or head hanging"
    }
}

/// What the reviewer reports. Fields are generated in order, so the literal description comes before any judgment.
@available(iOS 27.0, *)
@Generable(description: "A literal description of a cartoon character drawing")
private struct PoseVerdict {
    @Guide(description: "What the drawing shows, in 2 to 6 plain words, e.g. grey hamster standing")
    var seen: String

    @Guide(description: "True only if the character is clearly the supposed subject, not a different animal, creature or thing")
    var showsSubject: Bool

    @Guide(description: "The mouth exactly as drawn", .anyOf([PoseLabels.Mouth.bigSmile, PoseLabels.Mouth.smallSmile, PoseLabels.Mouth.neutral, PoseLabels.Mouth.frown, PoseLabels.Mouth.crying]))
    var mouth: String

    @Guide(description: "The eyes exactly as drawn", .anyOf([PoseLabels.Eyes.joyful, PoseLabels.Eyes.relaxed, PoseLabels.Eyes.droopy, PoseLabels.Eyes.teary]))
    var eyes: String

    @Guide(description: "True only if tears or teardrops are visibly drawn")
    var tears: Bool

    @Guide(description: "The body posture", .anyOf([PoseLabels.Posture.cheering, PoseLabels.Posture.relaxed, PoseLabels.Posture.slumped]))
    var posture: String

    @Guide(description: "True if it is clearly the same character as the reference drawing: same species, colors and markings. True if there is no reference drawing.")
    var sameCharacterAsReference: Bool
}

/// Wraps `ImageCreator`, Image Playground's only UI-free API. It works through iOS 26; iOS 27 moved Image
/// Playground to Private Cloud Compute and dropped it, so there the studio uses Image Playground's sheet instead.
@available(iOS, deprecated: 27.0, message: "ImageCreator is deprecated; move to a replacement when Apple ships a UI-free API.")
private struct PlaygroundRenderer {
    private let creator: ImageCreator
    private let style: ImagePlaygroundStyle

    /// Whether Image Playground can redraw an existing image with changes (iOS 27).
    static var canEdit: Bool {
        if #available(iOS 27.0, *) { return true }
        return false
    }

    /// The style asked for in Settings wasn't available, so another one is used.
    let usesFallbackStyle: Bool

    /// Uses the style chosen in Settings, falling back to the other on-device style if it isn't available.
    /// ChatGPT is never offered here (Image Playground only allows it in its own sheet), so the studio
    /// handles that choice itself; it maps to Animation in case it ever reaches this point.
    init(preferring choice: CompanionImageStyle) async throws {
        creator = try await ImageCreator()
        let styles = creator.availableStyles
        let wanted: ImagePlaygroundStyle
        switch choice {
        case .animation: wanted = .animation
        case .illustration: wanted = .illustration
        case .chatGPT: wanted = .animation
        }
        let preferred: [ImagePlaygroundStyle] = [wanted, .animation, .illustration]
        style = preferred.first { styles.contains($0) } ?? .animation
        usesFallbackStyle = style != wanted
    }

    func draw(_ concepts: [ImagePlaygroundConcept], editing: Bool) async throws -> CGImage {
        if #available(iOS 26.4, *) {
            var options = ImagePlaygroundOptions()
            options.personalization = .disabled
            if editing, #available(iOS 27.0, *) {
                // Redraw the reference character with the new expression instead of inventing a new one.
                // Variety stays at its default: a low setting kept the original face and hid the mood.
                options.creationStrategy = .editExisting
            }
            for try await image in creator.images(for: concepts, style: style, options: options, limit: 1) {
                return image.cgImage
            }
        } else {
            for try await image in creator.images(for: concepts, style: style, limit: 1) {
                return image.cgImage
            }
        }
        throw ImageCreator.Error.creationFailed
    }

    static func isCancellation(_ error: Error) -> Bool {
        (error as? ImageCreator.Error) == .creationCancelled
    }

    static func isUnsupported(_ error: Error) -> Bool {
        (error as? ImageCreator.Error) == .notSupported
    }

    /// Whether a simpler request or another attempt might succeed. Errors about the device, the language
    /// or the app being in the background won't change by asking differently.
    static func isWorthRetrying(_ error: Error) -> Bool {
        if error is CancellationError { return false }
        switch error as? ImageCreator.Error {
        case .notSupported, .unavailable, .backgroundCreationForbidden, .unsupportedLanguage, .creationCancelled:
            return false
        default:
            return true
        }
    }

    static func message(for error: Error) -> String {
        switch error as? ImageCreator.Error {
        case .notSupported:
            return "Image Playground isn't supported on this device, so companions can't be drawn here."
        case .unavailable:
            return "Image Playground isn't ready. Make sure Apple Intelligence is turned on and has finished downloading."
        case .backgroundCreationForbidden:
            return "Keep the app open while your companion is being drawn."
        case .unsupportedLanguage:
            return "Image Playground doesn't support this language yet. Try describing your companion in English."
        default:
            #if DEBUG
            return "Image Playground couldn't draw this character. Try a different description.\n(\(String(describing: error)))"
            #else
            return "Image Playground couldn't draw this character. Try a different description."
            #endif
        }
    }
}

/// Lifts the character off its generated background with Vision, then crops every pose to one shared
/// frame so swapping moods never makes the character jump or change size.
nonisolated enum CompanionCutout {
    /// Returns the cut-outs in the same order as `images`, or nil if any of them couldn't be lifted.
    @concurrent
    static func liftSubjects(from images: [CGImage]) async -> [CGImage]? {
        var lifted: [CGImage] = []
        for image in images {
            guard let cutout = try? await liftSubject(from: image) else { return nil }
            lifted.append(cutout)
        }

        let frames = lifted.compactMap(opaqueBounds)
        guard var frame = frames.first else { return nil }
        for other in frames.dropFirst() {
            frame = frame.union(other)
        }
        let margin = max(frame.width, frame.height) * 0.04
        frame = frame.insetBy(dx: -margin, dy: -margin).integral

        return lifted.map { image in
            let canvas = CGRect(x: 0, y: 0, width: image.width, height: image.height)
            return image.cropping(to: frame.intersection(canvas)) ?? image
        }
    }

    private static func liftSubject(from image: CGImage) async throws -> CGImage? {
        let handler = ImageRequestHandler(image)
        guard let observation = try await handler.perform(GenerateForegroundInstanceMaskRequest()),
              !observation.allInstances.isEmpty else { return nil }
        let buffer = try observation.generateMaskedImage(
            for: observation.allInstances,
            imageFrom: handler,
            croppedToInstancesExtent: false
        )
        let masked = CIImage(cvPixelBuffer: buffer)
        guard let cutout = CIContext().createCGImage(masked, from: masked.extent) else { return nil }
        return restoreMissedParts(of: cutout, from: image) ?? cutout
    }

    /// `isCutOff`, off the main thread.
    @concurrent
    static func isCutOffConcurrently(_ image: CGImage) async -> Bool {
        isCutOff(image)
    }

    /// Whether a drawing cuts the character off at its edge (an ear past the top, feet past the bottom).
    /// On a plain background the border should be nothing but background; character pixels there mean
    /// part of the character is missing from the drawing itself.
    static func isCutOff(_ image: CGImage) -> Bool {
        guard let pixels = rgbaPixels(of: image) else { return false }
        let width = image.width, height = image.height
        var border: [(Double, Double, Double)] = []
        for x in stride(from: 0, to: width, by: 3) {
            border.append(color(at: x, 1, in: pixels, width: width))
            border.append(color(at: x, height - 2, in: pixels, width: width))
        }
        for y in stride(from: 0, to: height, by: 3) {
            border.append(color(at: 1, y, in: pixels, width: width))
            border.append(color(at: width - 2, y, in: pixels, width: width))
        }
        // The background is the most common border color; use the median of each channel.
        func median(_ values: [Double]) -> Double { values.sorted()[values.count / 2] }
        let background = (median(border.map(\.0)), median(border.map(\.1)), median(border.map(\.2)))
        let differing = border.filter { c in
            let difference = max(abs(c.0 - background.0), abs(c.1 - background.1), abs(c.2 - background.2))
            guard difference > 0.15 else { return false }
            let ratios = [c.0 / max(background.0, 0.01), c.1 / max(background.1, 0.01), c.2 / max(background.2, 0.01)]
            let isShadow = ratios.max()! < 0.97 && ratios.max()! - ratios.min()! < 0.07
            return !isShadow
        }.count
        // A busy background makes the border vary everywhere; only a plain one with a few odd stretches counts.
        let share = Double(differing) / Double(border.count)
        return share > 0.004 && share < 0.25
    }

    /// Vision often leaves out parts of a character when lifting it: feet it mistakes for the ground or a shadow,
    /// pale ears or tails against a light background. When the drawing has a plain background, the drawing
    /// itself shows where the character is, so character pixels the mask missed are added back, growing outward
    /// from what was kept. Pixels that look like a cast shadow (the background color, only darker) stay out.
    private static func restoreMissedParts(of cutout: CGImage, from original: CGImage) -> CGImage? {
        let width = original.width, height = original.height
        guard cutout.width == width, cutout.height == height,
              let drawing = rgbaPixels(of: original), var result = rgbaPixels(of: cutout) else { return nil }

        // The background must be plain: sample the border and require it to be nearly one color.
        var border: [(Double, Double, Double)] = []
        let inset = max(width / 100, 2)
        for x in stride(from: 0, to: width, by: 4) {
            border.append(color(at: x, inset, in: drawing, width: width))
            border.append(color(at: x, height - 1 - inset, in: drawing, width: width))
        }
        for y in stride(from: 0, to: height, by: 4) {
            border.append(color(at: inset, y, in: drawing, width: width))
            border.append(color(at: width - 1 - inset, y, in: drawing, width: width))
        }
        let count = Double(border.count)
        let background = (border.map(\.0).reduce(0, +) / count, border.map(\.1).reduce(0, +) / count, border.map(\.2).reduce(0, +) / count)
        let spread = border.map { abs($0.0 - background.0) + abs($0.1 - background.1) + abs($0.2 - background.2) }.reduce(0, +) / count
        guard spread < 0.12 else { return nil }

        func isCharacter(_ c: (Double, Double, Double)) -> Bool {
            let difference = max(abs(c.0 - background.0), abs(c.1 - background.1), abs(c.2 - background.2))
            guard difference > 0.12 else { return false }
            // A cast shadow is the background color scaled darker: every channel shrinks by about the same ratio.
            let ratios = [c.0 / max(background.0, 0.01), c.1 / max(background.1, 0.01), c.2 / max(background.2, 0.01)]
            let isShadow = ratios.max()! < 0.97 && ratios.max()! - ratios.min()! < 0.07
            return !isShadow
        }

        // What the mask kept: its bounds, and seeds in its lower third to grow from.
        var minX = width, maxX = -1, minY = height, maxY = -1
        for y in 0..<height {
            for x in 0..<width where result[(y * width + x) * 4 + 3] > 128 {
                minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxY >= minY else { return nil }
        // Grow anywhere around the kept character, with room for parts that stick out (ears, tails, feet).
        let padX = (maxX - minX) / 6, padY = (maxY - minY) / 6
        let regionMinX = max(minX - padX, 0), regionMaxX = min(maxX + padX, width - 1)
        let regionTop = max(minY - padY, 0), regionBottom = min(maxY + padY, height - 1)

        var queue: [Int] = []
        var visited = [Bool](repeating: false, count: width * height)
        for y in minY...maxY {
            for x in minX...maxX where result[(y * width + x) * 4 + 3] > 128 {
                queue.append(y * width + x)
                visited[y * width + x] = true
            }
        }
        var restored = 0
        var head = 0
        while head < queue.count {
            let index = queue[head]; head += 1
            let x = index % width, y = index / width
            for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] {
                guard nx >= regionMinX, nx <= regionMaxX, ny >= regionTop, ny <= regionBottom else { continue }
                let neighbor = ny * width + nx
                guard !visited[neighbor] else { continue }
                visited[neighbor] = true
                let offset = neighbor * 4
                if result[offset + 3] > 128 {
                    queue.append(neighbor)
                } else if isCharacter(color(at: nx, ny, in: drawing, width: width)) {
                    result[offset] = drawing[offset]
                    result[offset + 1] = drawing[offset + 1]
                    result[offset + 2] = drawing[offset + 2]
                    result[offset + 3] = 255
                    restored += 1
                    queue.append(neighbor)
                }
            }
        }
        guard restored > 0 else { return nil }
        return image(from: &result, width: width, height: height)
    }

    private static func color(at x: Int, _ y: Int, in pixels: [UInt8], width: Int) -> (Double, Double, Double) {
        let offset = (y * width + x) * 4
        return (Double(pixels[offset]) / 255, Double(pixels[offset + 1]) / 255, Double(pixels[offset + 2]) / 255)
    }

    /// Premultiplied RGBA bytes, top row first.
    private static func rgbaPixels(of image: CGImage) -> [UInt8]? {
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        guard let context = CGContext(data: &pixels, width: image.width, height: image.height, bitsPerComponent: 8,
                                      bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return pixels
    }

    private static func image(from pixels: inout [UInt8], width: Int, height: Int) -> CGImage? {
        pixels.withUnsafeMutableBytes { buffer in
            CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage()
        }
    }

    /// The bounding box of the visible pixels, in the image's top-left pixel coordinates.
    private static func opaqueBounds(of image: CGImage) -> CGRect? {
        // Scan a small copy; a few pixels of slack is covered by the crop margin.
        let scale = min(1, 256 / CGFloat(max(image.width, image.height)))
        let width = max(1, Int(CGFloat(image.width) * scale))
        let height = max(1, Int(CGFloat(image.height) * scale))
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let data = context.data else { return nil }

        let pixels = data.bindMemory(to: UInt8.self, capacity: context.bytesPerRow * height)
        var minX = width, minY = height, maxX = -1, maxY = -1
        for y in 0..<height {
            for x in 0..<width where pixels[y * context.bytesPerRow + x * 4 + 3] > 24 {
                minX = min(minX, x)
                maxX = max(maxX, x)
                minY = min(minY, y)
                maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        return CGRect(
            x: CGFloat(minX) / scale,
            y: CGFloat(minY) / scale,
            width: CGFloat(maxX - minX + 1) / scale,
            height: CGFloat(maxY - minY + 1) / scale
        )
    }
}
