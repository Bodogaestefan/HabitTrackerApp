import PencilKit
import UIKit

/// A photo or sketch the user starts a companion from. Apple Intelligence designs the character from it,
/// and Image Playground uses it as the reference for the drawings.
enum CompanionReference {
    case photo(UIImage)
    case sketch(PKDrawing)

    /// What the model and the drawing step look at.
    var image: UIImage {
        switch self {
        case .photo(let photo):
            return photo
        case .sketch(let drawing):
            // Dark strokes on white, so the sketch reads clearly in any appearance.
            let bounds = drawing.bounds.insetBy(dx: -24, dy: -24)
            let renderer = UIGraphicsImageRenderer(bounds: bounds)
            return renderer.image { context in
                UIColor.white.setFill()
                context.fill(bounds)
                UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
                    drawing.image(from: bounds, scale: 2).draw(in: bounds)
                }
            }
        }
    }

    var kind: String {
        switch self {
        case .photo: return "photo"
        case .sketch: return "sketch"
        }
    }
}
