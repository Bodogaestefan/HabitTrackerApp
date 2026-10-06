import SwiftUI

/// Sprout, the companion every user starts with. It's drawn entirely in code, so it works on every
/// iPhone, every mood is exactly right, and its eyes can blink. Designed in a 512 × 512 space with the
/// feet resting near the bottom edge; `DefaultCompanion` renders it into the companion artwork files.
struct SproutArt: View {
    let mood: CompanionMood
    var eyesClosed = false

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 512
            context.translateBy(x: (size.width - 512 * scale) / 2, y: (size.height - 512 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            SproutPainter(mood: mood, eyesClosed: eyesClosed).draw(in: &context)
        }
    }
}

private struct SproutPainter {
    let mood: CompanionMood
    let eyesClosed: Bool

    // Palette
    private let bodyTop = Color(red: 0.66, green: 0.93, blue: 0.73)
    private let bodyBottom = Color(red: 0.25, green: 0.73, blue: 0.54)
    private let outline = Color(red: 0.09, green: 0.40, blue: 0.32)
    private let belly = Color(red: 0.91, green: 0.99, blue: 0.91)
    private let leafLight = Color(red: 0.60, green: 0.89, blue: 0.38)
    private let leafDark = Color(red: 0.27, green: 0.65, blue: 0.27)
    private let ink = Color(red: 0.12, green: 0.15, blue: 0.21)
    private let cheek = Color(red: 1.0, green: 0.55, blue: 0.60)
    private let mouthFill = Color(red: 0.45, green: 0.11, blue: 0.17)
    private let tongue = Color(red: 1.0, green: 0.52, blue: 0.57)
    private let tear = Color(red: 0.55, green: 0.80, blue: 1.0)

    private let leftEye = CGPoint(x: 208, y: 300)
    private let rightEye = CGPoint(x: 304, y: 300)

    private var bodyShading: GraphicsContext.Shading {
        .linearGradient(Gradient(colors: [bodyTop, bodyBottom]), startPoint: CGPoint(x: 256, y: 190), endPoint: CGPoint(x: 256, y: 465))
    }

    func draw(in context: inout GraphicsContext) {
        drawFeet(in: &context)
        drawArms(in: &context)
        drawBody(in: &context)
        drawSprout(in: &context)
        drawCheeks(in: &context)
        drawEyes(in: &context)
        drawMouth(in: &context)
    }

    // MARK: - Body

    private var bodyPath: Path {
        var path = Path()
        path.move(to: CGPoint(x: 256, y: 190))
        path.addCurve(to: CGPoint(x: 402, y: 362), control1: CGPoint(x: 352, y: 190), control2: CGPoint(x: 406, y: 270))
        path.addCurve(to: CGPoint(x: 256, y: 466), control1: CGPoint(x: 398, y: 442), control2: CGPoint(x: 332, y: 466))
        path.addCurve(to: CGPoint(x: 110, y: 362), control1: CGPoint(x: 180, y: 466), control2: CGPoint(x: 114, y: 442))
        path.addCurve(to: CGPoint(x: 256, y: 190), control1: CGPoint(x: 106, y: 270), control2: CGPoint(x: 160, y: 190))
        path.closeSubpath()
        return path
    }

    private func drawBody(in context: inout GraphicsContext) {
        context.fill(bodyPath, with: bodyShading)
        context.drawLayer { layer in
            layer.clip(to: bodyPath)
            layer.fill(Path(ellipseIn: CGRect(x: 166, y: 340, width: 180, height: 132)), with: .color(belly.opacity(0.85)))
            // Soft light from the top left.
            layer.addFilter(.blur(radius: 10))
            layer.fill(Path(ellipseIn: CGRect(x: 138, y: 214, width: 92, height: 54)), with: .color(.white.opacity(0.4)))
        }
        context.stroke(bodyPath, with: .color(outline), style: StrokeStyle(lineWidth: 7, lineJoin: .round))
    }

    private func drawFeet(in context: inout GraphicsContext) {
        for center in [CGPoint(x: 200, y: 464), CGPoint(x: 312, y: 464)] {
            let foot = Path(ellipseIn: CGRect(x: center.x - 40, y: center.y - 18, width: 80, height: 36))
            context.fill(foot, with: .color(bodyBottom))
            context.stroke(foot, with: .color(outline), lineWidth: 7)
        }
    }

    private func drawArms(in context: inout GraphicsContext) {
        // Angles are measured from hanging straight down; positive swings the left arm outward.
        let angle: Double
        let shoulderY: Double
        switch mood {
        case .energetic: (angle, shoulderY) = (142, 322)
        case .content: (angle, shoulderY) = (38, 336)
        case .lazy: (angle, shoulderY) = (16, 348)
        }
        for side in [-1.0, 1.0] {
            var arm = context
            arm.translateBy(x: 256 + side * 128, y: shoulderY)
            arm.rotate(by: .degrees(-side * angle))
            let shape = Path(roundedRect: CGRect(x: -18, y: 0, width: 36, height: 84), cornerRadius: 18)
            arm.fill(shape, with: .linearGradient(Gradient(colors: [bodyTop, bodyBottom]), startPoint: .zero, endPoint: CGPoint(x: 0, y: 84)))
            arm.stroke(shape, with: .color(outline), lineWidth: 7)
        }
    }

    // MARK: - Sprout

    private func drawSprout(in context: inout GraphicsContext) {
        let tip = CGPoint(x: 256, y: 146)
        var stem = Path()
        stem.move(to: CGPoint(x: 256, y: 196))
        stem.addQuadCurve(to: tip, control: CGPoint(x: 264, y: 170))
        context.stroke(stem, with: .color(leafDark), style: StrokeStyle(lineWidth: 10, lineCap: .round))

        let spread: Double
        switch mood {
        case .energetic: spread = 38
        case .content: spread = 56
        case .lazy: spread = 128
        }
        for side in [-1.0, 1.0] {
            var leaf = context
            leaf.translateBy(x: tip.x, y: tip.y)
            leaf.rotate(by: .degrees(side * spread))
            var shape = Path()
            shape.move(to: .zero)
            shape.addQuadCurve(to: CGPoint(x: 0, y: -78), control: CGPoint(x: -34, y: -36))
            shape.addQuadCurve(to: .zero, control: CGPoint(x: 34, y: -36))
            shape.closeSubpath()
            leaf.fill(shape, with: .linearGradient(Gradient(colors: [leafLight, leafDark]), startPoint: CGPoint(x: 0, y: -78), endPoint: .zero))
            leaf.stroke(shape, with: .color(outline), style: StrokeStyle(lineWidth: 6, lineJoin: .round))
            var vein = Path()
            vein.move(to: CGPoint(x: 0, y: -8))
            vein.addQuadCurve(to: CGPoint(x: 0, y: -62), control: CGPoint(x: 4, y: -36))
            leaf.stroke(vein, with: .color(outline.opacity(0.45)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        }
    }

    // MARK: - Face

    private func drawCheeks(in context: inout GraphicsContext) {
        let opacity: Double
        switch mood {
        case .energetic: opacity = 0.8
        case .content: opacity = 0.55
        case .lazy: opacity = 0.3
        }
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: 4))
            for x in [170.0, 342.0] {
                layer.fill(Path(ellipseIn: CGRect(x: x - 23, y: 330, width: 46, height: 26)), with: .color(cheek.opacity(opacity)))
            }
        }
    }

    private func drawEyes(in context: inout GraphicsContext) {
        let round = StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round)
        switch mood {
        case .energetic:
            // Squeezed shut with joy: ^ ^
            for eye in [leftEye, rightEye] {
                var arc = Path()
                arc.move(to: CGPoint(x: eye.x - 24, y: eye.y + 10))
                arc.addQuadCurve(to: CGPoint(x: eye.x + 24, y: eye.y + 10), control: CGPoint(x: eye.x, y: eye.y - 28))
                context.stroke(arc, with: .color(ink), style: round)
            }

        case .content:
            for eye in [leftEye, rightEye] {
                if eyesClosed {
                    context.stroke(closedEye(at: eye), with: .color(ink), style: round)
                } else {
                    openEye(at: eye, size: CGSize(width: 44, height: 56), in: &context)
                }
            }

        case .lazy:
            for (index, eye) in [leftEye, rightEye].enumerated() {
                let inward: Double = index == 0 ? 1 : -1
                let center = CGPoint(x: eye.x, y: eye.y + 8)
                if eyesClosed {
                    context.stroke(closedEye(at: center), with: .color(ink), style: round)
                } else {
                    openEye(at: center, size: CGSize(width: 40, height: 50), lookingDown: true, in: &context)
                    // A heavy upper lid that slopes down toward the outer corner.
                    var lid = Path()
                    lid.move(to: CGPoint(x: center.x - 30, y: center.y - 40))
                    lid.addLine(to: CGPoint(x: center.x + 30, y: center.y - 40))
                    lid.addLine(to: CGPoint(x: center.x + 30, y: center.y - 8 - inward * 8))
                    lid.addLine(to: CGPoint(x: center.x - 30, y: center.y - 8 + inward * 8))
                    lid.closeSubpath()
                    context.fill(lid, with: bodyShading)
                    var lidLine = Path()
                    lidLine.move(to: CGPoint(x: center.x - 22, y: center.y - 8 + inward * 6))
                    lidLine.addLine(to: CGPoint(x: center.x + 22, y: center.y - 8 - inward * 6))
                    context.stroke(lidLine, with: .color(ink), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                }
                // Brows tilted up toward the middle.
                var brow = Path()
                brow.move(to: CGPoint(x: eye.x - inward * 26, y: eye.y - 40))
                brow.addLine(to: CGPoint(x: eye.x + inward * 20, y: eye.y - 54))
                context.stroke(brow, with: .color(outline), style: StrokeStyle(lineWidth: 8, lineCap: .round))
            }
            drawTear(at: CGPoint(x: leftEye.x - 18, y: 350), in: &context)
        }
    }

    private func openEye(at center: CGPoint, size: CGSize, lookingDown: Bool = false, in context: inout GraphicsContext) {
        context.fill(Path(ellipseIn: CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)), with: .color(ink))
        let big = lookingDown ? CGPoint(x: center.x + 7, y: center.y - 2) : CGPoint(x: center.x + 8, y: center.y - 12)
        let small = lookingDown ? CGPoint(x: center.x - 8, y: center.y + 14) : CGPoint(x: center.x - 9, y: center.y + 12)
        context.fill(Path(ellipseIn: CGRect(x: big.x - 10, y: big.y - 10, width: 20, height: 20)), with: .color(.white))
        context.fill(Path(ellipseIn: CGRect(x: small.x - 5, y: small.y - 5, width: 10, height: 10)), with: .color(.white.opacity(0.9)))
    }

    private func closedEye(at center: CGPoint) -> Path {
        var arc = Path()
        arc.move(to: CGPoint(x: center.x - 22, y: center.y))
        arc.addQuadCurve(to: CGPoint(x: center.x + 22, y: center.y), control: CGPoint(x: center.x, y: center.y + 16))
        return arc
    }

    private func drawTear(at point: CGPoint, in context: inout GraphicsContext) {
        var drop = Path()
        drop.move(to: CGPoint(x: point.x, y: point.y - 22))
        drop.addQuadCurve(to: CGPoint(x: point.x + 11, y: point.y + 2), control: CGPoint(x: point.x + 9, y: point.y - 8))
        drop.addArc(center: CGPoint(x: point.x, y: point.y + 2), radius: 11, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        drop.addQuadCurve(to: CGPoint(x: point.x, y: point.y - 22), control: CGPoint(x: point.x - 9, y: point.y - 8))
        drop.closeSubpath()
        context.fill(drop, with: .color(tear))
        context.stroke(drop, with: .color(Color(red: 0.3, green: 0.55, blue: 0.85)), lineWidth: 3)
        context.fill(Path(ellipseIn: CGRect(x: point.x - 5, y: point.y - 4, width: 5, height: 7)), with: .color(.white.opacity(0.9)))
    }

    private func drawMouth(in context: inout GraphicsContext) {
        switch mood {
        case .energetic:
            var mouth = Path()
            mouth.move(to: CGPoint(x: 224, y: 334))
            mouth.addLine(to: CGPoint(x: 288, y: 334))
            mouth.addQuadCurve(to: CGPoint(x: 224, y: 334), control: CGPoint(x: 256, y: 400))
            mouth.closeSubpath()
            context.fill(mouth, with: .color(mouthFill))
            context.drawLayer { layer in
                layer.clip(to: mouth)
                layer.fill(Path(ellipseIn: CGRect(x: 236, y: 352, width: 40, height: 26)), with: .color(tongue))
            }
            context.stroke(mouth, with: .color(ink), style: StrokeStyle(lineWidth: 6, lineJoin: .round))

        case .content:
            var smile = Path()
            smile.move(to: CGPoint(x: 236, y: 340))
            smile.addQuadCurve(to: CGPoint(x: 276, y: 340), control: CGPoint(x: 256, y: 360))
            context.stroke(smile, with: .color(ink), style: StrokeStyle(lineWidth: 7, lineCap: .round))

        case .lazy:
            var frown = Path()
            frown.move(to: CGPoint(x: 238, y: 362))
            frown.addQuadCurve(to: CGPoint(x: 274, y: 362), control: CGPoint(x: 256, y: 344))
            context.stroke(frown, with: .color(ink), style: StrokeStyle(lineWidth: 7, lineCap: .round))
        }
    }
}
