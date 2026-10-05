import Combine
import CoreImage
import FoundationModels
import ImagePlayground
import SwiftUI
import UIKit
import Vision

/// Draws the companion in all three moods with Image Playground's on-device Animation style, in the background
/// (no Playground UI), then lifts the character off its background so it can be animated.
///
/// The on-device image model tends to soften emotions and copy the reference pose, so on iOS 27 every pose is
/// checked by the on-device Apple Intelligence model and redrawn, more exaggerated, if the mood doesn't read.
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

    /// The normal pose is drawn first and becomes the reference the other moods are redrawn from,
    /// so all three show the same character.
    static let drawingOrder: [CompanionMood] = [.content, .energetic, .lazy]
    static let maxAttempts = 3

    var isWorking: Bool { step != .idle }

    private init() {}

    /// Draws every mood pose. `onPose` receives each drawing as soon as it's made, before the cut-out step.
    func drawArtwork(
        for character: CustomCharacterData,
        onPose: (CompanionMood, UIImage) -> Void
    ) async throws -> CompanionArtwork {
        defer { step = .idle }
        let renderer = try await PlaygroundRenderer()
        let reviewer = PoseReviewer.makeIfAvailable()

        var drawn: [CompanionMood: CGImage] = [:]
        var missingMoods: Set<CompanionMood> = []
        var weakMoods: Set<CompanionMood> = []
        for mood in Self.drawingOrder {
            try Task.checkCancellation()
            let reference = drawn[.content]
            do {
                let pose = try await drawPose(mood, of: character, reference: reference, renderer: renderer, reviewer: reviewer, onPose: onPose)
                drawn[mood] = pose.image
                onPose(mood, UIImage(cgImage: pose.image))
                if !pose.confirmed {
                    weakMoods.insert(mood)
                }
            } catch let error where reference != nil && !Self.isCancellation(error) {
                // The normal pose stands in for a mood that couldn't be drawn at all.
                print("Companion \(mood.rawValue) pose failed: \(error)")
                missingMoods.insert(mood)
            }
        }

        step = .bringingToLife
        let moods = Array(drawn.keys)
        var artwork: CompanionArtwork
        if let cutouts = await CompanionCutout.liftSubjects(from: moods.compactMap { drawn[$0] }) {
            let poses = Dictionary(uniqueKeysWithValues: zip(moods, cutouts.map { UIImage(cgImage: $0) }))
            artwork = CompanionArtwork(poses: poses, isCutout: true)
        } else {
            artwork = CompanionArtwork(poses: drawn.mapValues { UIImage(cgImage: $0) }, isCutout: false)
        }
        artwork.missingMoods = missingMoods
        artwork.unconfirmedMoods = reviewer == nil ? [] : weakMoods
        return artwork
    }

    /// Draws one mood, checking each attempt and redrawing it more exaggerated until the mood reads clearly.
    /// Returns the best attempt and whether the check confirmed it.
    private func drawPose(
        _ mood: CompanionMood,
        of character: CustomCharacterData,
        reference: CGImage?,
        renderer: PlaygroundRenderer,
        reviewer: PoseReviewer?,
        onPose: (CompanionMood, UIImage) -> Void
    ) async throws -> (image: CGImage, confirmed: Bool) {
        var best: (image: CGImage, score: Int)?
        var lastError: Error?

        for attempt in 1...Self.maxAttempts {
            try Task.checkCancellation()
            step = .drawing(mood, attempt: attempt)
            let exaggerated = attempt > 1
            // Last resort: drop the reference image, which the model sometimes copies expression and all.
            let useReference = reference != nil && attempt < Self.maxAttempts

            let image: CGImage
            do {
                image = try await renderer.draw(
                    CompanionArtPrompt.concepts(for: character, mood: mood, reference: useReference ? reference : nil, exaggerated: exaggerated),
                    editing: useReference
                )
            } catch where !Self.isCancellation(error) {
                print("Companion \(mood.rawValue) attempt \(attempt) failed: \(error)")
                lastError = error
                continue
            }

            guard let reviewer else {
                return (image, true)
            }
            onPose(mood, UIImage(cgImage: image))
            step = .checking(mood)
            guard let review = await reviewer.review(image, shouldShow: mood, reference: reference) else {
                // The check itself failed; don't hold the drawing back because of it.
                return (image, true)
            }
            print("Companion \(mood.rawValue) attempt \(attempt): \(review)")
            if review.passes {
                return (image, true)
            }
            if review.score > (best?.score ?? -1) {
                best = (image, review.score)
            }
        }

        if let best {
            return (best.image, false)
        }
        throw lastError ?? CancellationError()
    }

    private static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || PlaygroundRenderer.isCancellation(error)
    }

    /// A friendly explanation for a failed drawing, or nil if the user cancelled.
    static func message(for error: Error) -> String? {
        if isCancellation(error) { return nil }
        return PlaygroundRenderer.message(for: error)
    }
}

/// The hidden prompt behind every companion drawing. Image Playground responds best to several short
/// concepts, so the mood, the character and the framing are passed separately. The mood comes first and
/// is spelled out in face, eyes and body language, because a single soft phrase barely changes the drawing.
enum CompanionArtPrompt {
    static func concepts(
        for character: CustomCharacterData,
        mood: CompanionMood,
        reference: CGImage?,
        exaggerated: Bool = false
    ) -> [ImagePlaygroundConcept] {
        var concepts: [ImagePlaygroundConcept] = expression(for: mood).map { .text($0) }
        if exaggerated, mood != .content {
            concepts.insert(.text("exaggerated cartoon emotion, obvious at first glance"), at: 0)
        }
        if let reference {
            concepts.append(.image(reference))
        }
        concepts.append(.text(subject(for: character)))
        concepts.append(.text("full body, centered, facing the viewer, plain soft background"))
        return concepts
    }

    static func subject(for character: CustomCharacterData) -> String {
        let appearance = character.appearance.trimmingCharacters(in: .whitespacesAndNewlines)
        let look = appearance.isEmpty ? character.speciesTitle : appearance
        // Kept emotion-neutral so it doesn't pull every pose toward a smile.
        return "\(look), cute mascot creature with big expressive eyes and a clearly readable face"
    }

    static func expression(for mood: CompanionMood) -> [String] {
        switch mood {
        case .energetic:
            return [
                "extremely happy, ecstatic, laughing out loud",
                "huge wide open-mouth smile, eyes curved shut with joy, rosy blushing cheeks",
                "jumping in the air with both arms raised high in celebration"
            ]
        case .content:
            return [
                "neutral calm everyday expression, small relaxed closed-mouth smile",
                "eyes fully open, looking straight ahead",
                "standing still, arms relaxed at its sides"
            ]
        case .lazy:
            return [
                "very sad and unhappy, crying",
                "big tears running down its cheeks, deep frown, eyebrows tilted up, teary eyes looking down",
                "slumped shoulders, head hanging low, arms drooping"
            ]
        }
    }
}

/// Uses the on-device Apple Intelligence model (iOS 27, which can see images) to check that a drawing shows
/// the intended mood and is still the same character as the normal pose.
struct PoseReviewer {
    struct Review: CustomStringConvertible {
        var matchesMood: Bool
        var sameCharacter: Bool
        var intensity: Int

        var passes: Bool { matchesMood && sameCharacter && intensity >= 6 }
        var score: Int { (matchesMood ? 100 : 0) + (sameCharacter ? 50 : 0) + intensity }
        var description: String { "mood \(matchesMood ? "ok" : "wrong"), same character \(sameCharacter), intensity \(intensity)/10" }
    }

    static func makeIfAvailable() -> PoseReviewer? {
        guard #available(iOS 27.0, *) else { return nil }
        let model = SystemLanguageModel.default
        guard model.isAvailable, model.capabilities.contains(.vision) else { return nil }
        return PoseReviewer()
    }

    func review(_ image: CGImage, shouldShow mood: CompanionMood, reference: CGImage?) async -> Review? {
        guard #available(iOS 27.0, *) else { return nil }
        do {
            return try await Self.ask(image, mood: mood, reference: reference)
        } catch {
            print("Companion pose check failed: \(error)")
            return nil
        }
    }

    @available(iOS 27.0, *)
    private static func ask(_ image: CGImage, mood: CompanionMood, reference: CGImage?) async throws -> Review {
        let session = LanguageModelSession(instructions: """
            You check drawings of a cartoon companion character for a habit app. Judge only what is visible \
            in the face and body language. Be strict: a gentle smile is neutral, not very happy, and a plain \
            face is neutral, not sad.
            """)
        let response = try await session.respond(generating: PoseVerdict.self) {
            if let reference {
                "Reference drawing of the character:"
                Attachment(reference)
                "Drawing to check:"
            } else {
                "Drawing to check:"
            }
            Attachment(image)
            "What emotion does the character in the drawing to check show?"
        }
        let verdict = response.content
        return Review(
            matchesMood: verdict.emotion == label(for: mood),
            // The normal pose has nothing to compare against.
            sameCharacter: reference == nil || verdict.sameCharacterAsReference,
            intensity: verdict.intensity
        )
    }

    private static func label(for mood: CompanionMood) -> String {
        switch mood {
        case .energetic: return "very happy"
        case .content: return "neutral"
        case .lazy: return "sad"
        }
    }
}

@available(iOS 27.0, *)
@Generable(description: "A strict assessment of a character drawing")
private struct PoseVerdict {
    @Guide(description: "The emotion the character shows", .anyOf(["very happy", "neutral", "sad"]))
    var emotion: String

    @Guide(description: "How strongly and obviously that emotion shows, from 0 (barely) to 10 (unmistakable)", .range(0...10))
    var intensity: Int

    @Guide(description: "True if it is clearly the same character as the reference drawing: same species, colors and signature features. True if there is no reference drawing.")
    var sameCharacterAsReference: Bool
}

/// Wraps `ImageCreator`, Image Playground's only UI-free API. Apple deprecated it in iOS 27 in favor of the
/// Playground sheet, but it still works and is what lets the companion be drawn without showing that UI.
@available(iOS, deprecated: 27.0, message: "ImageCreator is deprecated; move to a replacement when Apple ships a UI-free API.")
private struct PlaygroundRenderer {
    private let creator: ImageCreator
    private let style: ImagePlaygroundStyle

    init() async throws {
        creator = try await ImageCreator()
        // On-device styles only; the external ChatGPT provider is never used.
        let styles = creator.availableStyles
        let preferred: [ImagePlaygroundStyle] = [.animation, .illustration]
        style = preferred.first { styles.contains($0) } ?? .animation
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

    static func message(for error: Error) -> String {
        switch error as? ImageCreator.Error {
        case .notSupported:
            return "Image Playground isn't supported on this device, so your companion will use its icon."
        case .unavailable:
            return "Image Playground isn't ready. Make sure Apple Intelligence is turned on and has finished downloading."
        case .backgroundCreationForbidden:
            return "Keep the app open while your companion is being drawn."
        case .unsupportedLanguage:
            return "Image Playground doesn't support this language yet. Try describing your companion in English."
        default:
            return "Image Playground couldn't draw this character. Try a different description."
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
        return CIContext().createCGImage(masked, from: masked.extent)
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
