import SwiftUI
import UIKit

/// Sprout, the free companion every user starts with and No. 001 in every collection. It's rendered from
/// `SproutArt` into ordinary artwork, so it's stored, shown and chosen like any designed companion.
enum DefaultCompanion {
    /// Bump when `SproutArt` changes so existing collections get the new drawing.
    static let version = 1

    static let character = CustomCharacterData(
        name: "Sprout",
        speciesTitle: "Seedling Spirit",
        subject: "seedling",
        motto: "Little by little, we grow.",
        appearance: "round mint-green seedling spirit with a two-leaf sprout on its head, a pale belly and stubby arms"
    )

    /// Sprout's card color in the collection.
    static let tint: [Double] = [0.36, 0.80, 0.60]

    /// Draws every pose, plus eyes-closed versions for blinking. Very happy already has its eyes squeezed
    /// shut, so it doesn't blink.
    @MainActor
    static func renderArtwork() -> (artwork: CompanionArtwork, blinks: [CompanionMood: UIImage]) {
        var poses: [CompanionMood: UIImage] = [:]
        var blinks: [CompanionMood: UIImage] = [:]
        for mood in CompanionMood.allCases {
            poses[mood] = render(mood, eyesClosed: false)
            if mood != .energetic {
                blinks[mood] = render(mood, eyesClosed: true)
            }
        }
        return (CompanionArtwork(poses: poses, isCutout: true), blinks)
    }

    /// Renders one pose, cropped to the same frame for every mood so swapping poses never shifts the character.
    @MainActor
    private static func render(_ mood: CompanionMood, eyesClosed: Bool) -> UIImage? {
        let renderer = ImageRenderer(content: SproutArt(mood: mood, eyesClosed: eyesClosed).frame(width: 512, height: 512))
        renderer.scale = 2
        let frame = CGRect(x: 50, y: 78, width: 412, height: 412)
        guard let image = renderer.cgImage,
              let cropped = image.cropping(to: frame.applying(CGAffineTransform(scaleX: 2, y: 2))) else { return nil }
        return UIImage(cgImage: cropped)
    }
}
