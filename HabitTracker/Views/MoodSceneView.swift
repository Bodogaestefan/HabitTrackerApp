import SwiftUI

/// The living backdrop behind the companion, one painted scene per mood:
/// - very happy: a sunny meadow with a glowing sun, drifting clouds, flowers and rising sparkles
/// - normal: a soft pastel afternoon with a hazy sun, slow clouds, swaying grass and floating pollen
/// - sad: a rainy dusk with heavy clouds, two layers of rain, puddle ripples and the odd flash of lightning
///
/// Everything is drawn in a single Canvas driven by the clock, so the scenes cost little and never drift
/// out of sync. The ground line sits where the companion's feet land.
struct MoodSceneView: View {
    let mood: CompanionMood

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            scene(for: mood)
                .id(mood)
                .transition(.opacity)
        }
        .animation(.easeInOut(duration: 0.9), value: mood)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func scene(for mood: CompanionMood) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            // Wrap hourly to keep the trigonometry precise.
            let time = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)
            Canvas { context, size in
                switch mood {
                case .energetic: SunnyMeadow.draw(in: &context, size: size, time: time)
                case .content: PastelAfternoon.draw(in: &context, size: size, time: time)
                case .lazy: RainyDusk.draw(in: &context, size: size, time: time)
                }
            }
        }
    }
}

// MARK: - Very happy: sunny meadow

private enum SunnyMeadow {
    static func draw(in context: inout GraphicsContext, size: CGSize, time: Double) {
        let w = size.width, h = size.height

        Paint.sky(in: &context, size: size, colors: CompanionMood.energetic.skyColors)

        // Sun: wide halo, slowly turning rays, glowing disk.
        let sun = CGPoint(x: w * 0.8, y: h * 0.27)
        let radius = h * 0.13
        let pulse = 1 + 0.04 * sin(time * 1.6)
        Paint.glow(in: &context, at: sun, radius: radius * 3.4 * pulse, color: Color(red: 1.0, green: 0.86, blue: 0.45), opacity: 0.65)
        context.drawLayer { layer in
            layer.translateBy(x: sun.x, y: sun.y)
            layer.rotate(by: .radians(time * 0.12))
            layer.addFilter(.blur(radius: 1.5))
            for ray in 0..<12 {
                let angle = Double(ray) / 12 * 2 * .pi
                let length = radius * (ray.isMultiple(of: 2) ? 1.05 : 0.75) * pulse
                var path = Path()
                path.move(to: CGPoint(x: cos(angle - 0.1) * radius * 1.2, y: sin(angle - 0.1) * radius * 1.2))
                path.addLine(to: CGPoint(x: cos(angle) * (radius * 1.2 + length), y: sin(angle) * (radius * 1.2 + length)))
                path.addLine(to: CGPoint(x: cos(angle + 0.1) * radius * 1.2, y: sin(angle + 0.1) * radius * 1.2))
                path.closeSubpath()
                layer.fill(path, with: .color(Color(red: 1.0, green: 0.92, blue: 0.6).opacity(0.3)))
            }
        }
        context.fill(
            Path(ellipseIn: CGRect(x: sun.x - radius, y: sun.y - radius, width: radius * 2, height: radius * 2)),
            with: .radialGradient(
                Gradient(colors: [Color(red: 1.0, green: 0.99, blue: 0.85), Color(red: 1.0, green: 0.80, blue: 0.30)]),
                center: CGPoint(x: sun.x - radius * 0.3, y: sun.y - radius * 0.3),
                startRadius: 0,
                endRadius: radius * 1.3
            )
        )

        // Fluffy clouds drifting right.
        for index in 0..<3 {
            let cloudWidth = w * (0.26 + 0.08 * Paint.random(index, 1))
            let x = Paint.drift(time: time, speed: 7 + 4 * Paint.random(index, 2), offset: Paint.random(index, 3), span: w, margin: cloudWidth)
            let y = h * (0.16 + 0.2 * Paint.random(index, 4))
            Paint.cloud(in: &context, at: CGPoint(x: x, y: y), width: cloudWidth, color: .white, shade: Color(red: 0.82, green: 0.88, blue: 0.98), opacity: 0.92)
        }

        // Rolling hills, far to near.
        Paint.hill(in: &context, size: size, baseline: 0.64, amplitude: 0.06, frequency: 1.1, phase: 0.4,
                   colors: [Color(red: 0.62, green: 0.86, blue: 0.58), Color(red: 0.50, green: 0.78, blue: 0.50)])
        Paint.hill(in: &context, size: size, baseline: 0.72, amplitude: 0.04, frequency: 1.6, phase: 2.1,
                   colors: [Color(red: 0.46, green: 0.80, blue: 0.44), Color(red: 0.34, green: 0.68, blue: 0.38)])
        Paint.hill(in: &context, size: size, baseline: 0.80, amplitude: 0.025, frequency: 0.9, phase: 4.0,
                   colors: [Color(red: 0.36, green: 0.72, blue: 0.40), Color(red: 0.22, green: 0.55, blue: 0.32)])

        // Little flowers nodding on the front hill.
        let petals: [Color] = [.white, Color(red: 1.0, green: 0.62, blue: 0.75), Color(red: 1.0, green: 0.86, blue: 0.35)]
        for index in 0..<18 {
            let x = w * Paint.random(index, 10)
            let y = h * (0.86 + 0.11 * Paint.random(index, 11))
            let sway = sin(time * 1.8 + Double(index)) * 1.5
            let flower = CGRect(x: x + sway - 2.5, y: y - 2.5, width: 5, height: 5)
            context.fill(Path(ellipseIn: flower), with: .color(petals[index % petals.count].opacity(0.9)))
            context.fill(Path(ellipseIn: flower.insetBy(dx: 1.6, dy: 1.6)), with: .color(Color(red: 1.0, green: 0.75, blue: 0.2)))
        }

        // Sparkles rising and twinkling.
        for index in 0..<14 {
            let rise = (time * (0.08 + 0.05 * Paint.random(index, 20)) + Paint.random(index, 21)).truncatingRemainder(dividingBy: 1)
            let x = w * Paint.random(index, 22) + sin(time * 1.2 + Double(index) * 2) * 8
            let y = h * (1.0 - rise * 1.1)
            let twinkle = 0.5 + 0.5 * sin(time * 3 + Double(index) * 1.7)
            let fade = min(1, rise * 4) * min(1, (1 - rise) * 3)
            Paint.sparkle(in: &context, at: CGPoint(x: x, y: y), radius: 3 + 2.5 * twinkle,
                          color: Color(red: 1.0, green: 0.97, blue: 0.8).opacity(0.9 * fade * (0.4 + 0.6 * twinkle)))
        }
    }
}

// MARK: - Normal: pastel afternoon

private enum PastelAfternoon {
    static func draw(in context: inout GraphicsContext, size: CGSize, time: Double) {
        let w = size.width, h = size.height

        Paint.sky(in: &context, size: size, colors: CompanionMood.content.skyColors)

        // A hazy sun resting low in the sky.
        let sun = CGPoint(x: w * 0.2, y: h * 0.42)
        let radius = h * 0.12
        Paint.glow(in: &context, at: sun, radius: radius * 3.2, color: Color(red: 1.0, green: 0.93, blue: 0.82), opacity: 0.8)
        context.fill(
            Path(ellipseIn: CGRect(x: sun.x - radius, y: sun.y - radius, width: radius * 2, height: radius * 2)),
            with: .color(Color(red: 1.0, green: 0.97, blue: 0.9).opacity(0.9))
        )

        // Slow clouds, some blushing pink.
        for index in 0..<4 {
            let cloudWidth = w * (0.22 + 0.1 * Paint.random(index, 31))
            let x = Paint.drift(time: time, speed: 3 + 2.5 * Paint.random(index, 32), offset: Paint.random(index, 33), span: w, margin: cloudWidth)
            let y = h * (0.14 + 0.28 * Paint.random(index, 34))
            let tint = index.isMultiple(of: 2) ? Color.white : Color(red: 1.0, green: 0.92, blue: 0.94)
            Paint.cloud(in: &context, at: CGPoint(x: x, y: y), width: cloudWidth, color: tint, shade: Color(red: 0.86, green: 0.84, blue: 0.95), opacity: 0.8)
        }

        Paint.hill(in: &context, size: size, baseline: 0.65, amplitude: 0.05, frequency: 1.3, phase: 1.0,
                   colors: [Color(red: 0.66, green: 0.80, blue: 0.84), Color(red: 0.56, green: 0.74, blue: 0.78)])
        Paint.hill(in: &context, size: size, baseline: 0.73, amplitude: 0.035, frequency: 1.7, phase: 3.2,
                   colors: [Color(red: 0.52, green: 0.78, blue: 0.68), Color(red: 0.42, green: 0.70, blue: 0.60)])
        Paint.hill(in: &context, size: size, baseline: 0.80, amplitude: 0.02, frequency: 1.0, phase: 5.1,
                   colors: [Color(red: 0.42, green: 0.72, blue: 0.58), Color(red: 0.30, green: 0.58, blue: 0.48)])

        // Grass tufts swaying in a light breeze.
        for index in 0..<26 {
            let x = w * Paint.random(index, 40)
            let y = h * (0.86 + 0.12 * Paint.random(index, 41))
            let sway = sin(time * 1.3 + x * 0.04) * 2.5
            var blade = Path()
            for lean in [-3.0, 0.0, 3.0] {
                blade.move(to: CGPoint(x: x + lean * 0.5, y: y))
                blade.addQuadCurve(to: CGPoint(x: x + lean + sway, y: y - 7), control: CGPoint(x: x + lean * 0.3, y: y - 4))
            }
            context.stroke(blade, with: .color(Color(red: 0.25, green: 0.52, blue: 0.42).opacity(0.7)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
        }

        // Pollen floating on the air.
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: 1))
            for index in 0..<12 {
                let x = Paint.drift(time: time, speed: 5 + 4 * Paint.random(index, 50), offset: Paint.random(index, 51), span: w, margin: 10)
                let y = h * (0.2 + 0.55 * Paint.random(index, 52)) + sin(time * 0.9 + Double(index)) * 6
                let dot = 2 + 2 * Paint.random(index, 53)
                layer.fill(Path(ellipseIn: CGRect(x: x - dot / 2, y: y - dot / 2, width: dot, height: dot)),
                           with: .color(Color(red: 1.0, green: 0.98, blue: 0.88).opacity(0.75)))
            }
        }
    }
}

// MARK: - Sad: rainy dusk

private enum RainyDusk {
    static func draw(in context: inout GraphicsContext, size: CGSize, time: Double) {
        let w = size.width, h = size.height
        let flash = lightning(at: time)

        Paint.sky(in: &context, size: size, colors: CompanionMood.lazy.skyColors)
        if flash.intensity > 0 {
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.85, green: 0.9, blue: 1.0).opacity(0.35 * flash.intensity)))
        }

        // Lightning bolt from the cloud base to the hills.
        if flash.intensity > 0.3 {
            var bolt = Path()
            var point = CGPoint(x: w * flash.x, y: h * 0.25)
            bolt.move(to: point)
            for step in 1...6 {
                point = CGPoint(x: point.x + (Paint.random(step, flash.seed) - 0.5) * 26, y: h * (0.25 + 0.075 * Double(step)))
                bolt.addLine(to: point)
            }
            context.drawLayer { layer in
                layer.addFilter(.blur(radius: 4))
                layer.stroke(bolt, with: .color(Color(red: 0.75, green: 0.85, blue: 1.0).opacity(flash.intensity)), lineWidth: 6)
            }
            context.stroke(bolt, with: .color(.white.opacity(flash.intensity)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
        }

        // Heavy clouds in two layers, lit up by lightning.
        let lit = flash.intensity * 0.25
        for index in 0..<4 {
            let cloudWidth = w * (0.42 + 0.12 * Paint.random(index, 60))
            let x = Paint.drift(time: time, speed: 2.5 + 2 * Paint.random(index, 61), offset: Paint.random(index, 62), span: w, margin: cloudWidth)
            Paint.cloud(in: &context, at: CGPoint(x: x, y: h * (0.06 + 0.1 * Paint.random(index, 63))), width: cloudWidth,
                        color: Color(red: 0.33 + lit, green: 0.37 + lit, blue: 0.48 + lit), shade: Color(red: 0.2, green: 0.23, blue: 0.32), opacity: 0.95)
        }
        for index in 0..<3 {
            let cloudWidth = w * (0.36 + 0.1 * Paint.random(index, 64))
            let x = Paint.drift(time: time, speed: 4 + 2 * Paint.random(index, 65), offset: Paint.random(index, 66), span: w, margin: cloudWidth)
            Paint.cloud(in: &context, at: CGPoint(x: x, y: h * (0.2 + 0.08 * Paint.random(index, 67))), width: cloudWidth,
                        color: Color(red: 0.26 + lit, green: 0.30 + lit, blue: 0.41 + lit), shade: Color(red: 0.16, green: 0.19, blue: 0.27), opacity: 0.9)
        }

        // Far rain falls behind the hills.
        Paint.rain(in: &context, size: size, time: time, count: 60, speed: 360, length: 10, width: 1, opacity: 0.24, seed: 70)

        Paint.hill(in: &context, size: size, baseline: 0.66, amplitude: 0.05, frequency: 1.2, phase: 0.8,
                   colors: [Color(red: 0.25, green: 0.33, blue: 0.40), Color(red: 0.21, green: 0.29, blue: 0.35)])
        Paint.hill(in: &context, size: size, baseline: 0.73, amplitude: 0.035, frequency: 1.5, phase: 2.6,
                   colors: [Color(red: 0.21, green: 0.31, blue: 0.35), Color(red: 0.17, green: 0.27, blue: 0.30)])

        // Low mist hanging over the valley.
        context.fill(
            Path(CGRect(x: 0, y: h * 0.62, width: w, height: h * 0.2)),
            with: .linearGradient(
                Gradient(colors: [.clear, Color(red: 0.6, green: 0.66, blue: 0.75).opacity(0.25), .clear]),
                startPoint: CGPoint(x: 0, y: h * 0.62),
                endPoint: CGPoint(x: 0, y: h * 0.82)
            )
        )

        Paint.hill(in: &context, size: size, baseline: 0.80, amplitude: 0.02, frequency: 0.9, phase: 4.4,
                   colors: [Color(red: 0.19, green: 0.29, blue: 0.31), Color(red: 0.12, green: 0.21, blue: 0.23)])

        // Puddles catching the rain.
        for (index, spot) in [CGPoint(x: 0.17, y: 0.9), CGPoint(x: 0.84, y: 0.92)].enumerated() {
            let center = CGPoint(x: w * spot.x, y: h * spot.y)
            let puddle = CGRect(x: center.x - 26, y: center.y - 5, width: 52, height: 10)
            context.fill(Path(ellipseIn: puddle), with: .color(Color(red: 0.45, green: 0.53, blue: 0.65).opacity(0.45 + 0.2 * flash.intensity)))
            for ring in 0..<2 {
                let progress = (time / 1.4 + Double(ring) * 0.5 + Double(index) * 0.3).truncatingRemainder(dividingBy: 1)
                let rx = 4 + 18 * progress, ry = 1.5 + 3.5 * progress
                let offsetX = (Paint.random(Int(time / 1.4) + ring, index + 80) - 0.5) * 20
                context.stroke(
                    Path(ellipseIn: CGRect(x: center.x + offsetX - rx, y: center.y - ry, width: rx * 2, height: ry * 2)),
                    with: .color(Color(red: 0.8, green: 0.86, blue: 0.95).opacity(0.6 * (1 - progress))),
                    lineWidth: 1
                )
            }
        }

        // Near rain in front of everything.
        Paint.rain(in: &context, size: size, time: time, count: 34, speed: 620, length: 18, width: 1.4, opacity: 0.45, seed: 90)
    }

    /// Lightning strikes at irregular moments: each 7-second window has a chance of one double flicker.
    private static func lightning(at time: Double) -> (intensity: Double, x: Double, seed: Int) {
        let window = 7.0
        let slot = Int(time / window)
        guard Paint.random(slot, 100) > 0.4 else { return (0, 0, 0) }
        let local = time - Double(slot) * window - Paint.random(slot, 101) * 5
        guard local > 0, local < 0.6 else { return (0, 0, 0) }
        let first = exp(-local * 14)
        let second = local > 0.18 ? exp(-(local - 0.18) * 10) * 0.75 : 0
        return (max(first, second), 0.15 + 0.7 * Paint.random(slot, 102), slot)
    }
}

// MARK: - Painting helpers

private enum Paint {
    /// A stable pseudo-random number in 0..<1, so scenery stays put from frame to frame.
    static func random(_ index: Int, _ salt: Int) -> Double {
        let value = sin(Double(index) * 12.9898 + Double(salt) * 78.233) * 43758.5453
        return value - floor(value)
    }

    /// The x position of something drifting right at `speed` points per second, wrapping around the scene.
    static func drift(time: Double, speed: Double, offset: Double, span: CGFloat, margin: CGFloat) -> CGFloat {
        let track = Double(span + margin * 2)
        let travelled = (time * speed + offset * track).truncatingRemainder(dividingBy: track)
        return CGFloat(travelled) - margin
    }

    static func sky(in context: inout GraphicsContext, size: CGSize, colors: [Color]) {
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(Gradient(colors: colors), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.8))
        )
    }

    static func glow(in context: inout GraphicsContext, at center: CGPoint, radius: CGFloat, color: Color, opacity: Double) {
        context.fill(
            Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
            with: .radialGradient(
                Gradient(colors: [color.opacity(opacity), color.opacity(opacity * 0.3), .clear]),
                center: center,
                startRadius: 0,
                endRadius: radius
            )
        )
    }

    /// A soft cloud: overlapping puffs on a flat base, shaded toward the bottom.
    static func cloud(in context: inout GraphicsContext, at center: CGPoint, width: CGFloat, color: Color, shade: Color, opacity: Double) {
        let height = width * 0.42
        var puffs = Path()
        puffs.addRoundedRect(
            in: CGRect(x: center.x - width / 2, y: center.y - height * 0.1, width: width, height: height * 0.42),
            cornerSize: CGSize(width: height * 0.21, height: height * 0.21)
        )
        puffs.addEllipse(in: CGRect(x: center.x - width * 0.4, y: center.y - height * 0.42, width: width * 0.42, height: height * 0.72))
        puffs.addEllipse(in: CGRect(x: center.x - width * 0.1, y: center.y - height * 0.68, width: width * 0.46, height: height * 0.95))
        puffs.addEllipse(in: CGRect(x: center.x + width * 0.17, y: center.y - height * 0.34, width: width * 0.3, height: height * 0.6))

        context.drawLayer { layer in
            layer.opacity = opacity
            layer.addFilter(.blur(radius: 1.2))
            layer.fill(puffs, with: .linearGradient(
                Gradient(colors: [color, color, shade]),
                startPoint: CGPoint(x: center.x, y: center.y - height * 0.7),
                endPoint: CGPoint(x: center.x, y: center.y + height * 0.32)
            ))
        }
    }

    /// A rolling hill filling the scene below a wavy ridge line.
    static func hill(in context: inout GraphicsContext, size: CGSize, baseline: CGFloat, amplitude: CGFloat,
                     frequency: CGFloat, phase: CGFloat, colors: [Color]) {
        let w = size.width, h = size.height
        func ridge(_ x: CGFloat) -> CGFloat {
            let u = x / max(w, 1) * frequency * 2 * .pi
            return h * baseline - h * amplitude * (0.6 * sin(u + phase) + 0.4 * sin(u * 1.7 + phase * 1.3))
        }
        var path = Path()
        path.move(to: CGPoint(x: 0, y: h))
        path.addLine(to: CGPoint(x: 0, y: ridge(0)))
        var x: CGFloat = 0
        while x < w {
            x = min(x + 6, w)
            path.addLine(to: CGPoint(x: x, y: ridge(x)))
        }
        path.addLine(to: CGPoint(x: w, y: h))
        path.closeSubpath()

        let top = h * (baseline - amplitude)
        context.fill(path, with: .linearGradient(Gradient(colors: colors), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: h)))
        // A light rim along the ridge gives each hill a lit edge.
        context.stroke(path, with: .color(.white.opacity(0.12)), lineWidth: 1)
    }

    /// A four-pointed twinkle star.
    static func sparkle(in context: inout GraphicsContext, at center: CGPoint, radius: CGFloat, color: Color) {
        var star = Path()
        for point in 0..<8 {
            let angle = Double(point) * .pi / 4 - .pi / 2
            let distance = point.isMultiple(of: 2) ? radius : radius * 0.28
            let position = CGPoint(x: center.x + cos(angle) * distance, y: center.y + sin(angle) * distance)
            if point == 0 { star.move(to: position) } else { star.addLine(to: position) }
        }
        star.closeSubpath()
        context.fill(star, with: .color(color))
    }

    /// Slanted rain streaks falling at `speed` points per second.
    static func rain(in context: inout GraphicsContext, size: CGSize, time: Double, count: Int,
                     speed: Double, length: CGFloat, width: CGFloat, opacity: Double, seed: Int) {
        let slant: CGFloat = 0.2
        var streaks = Path()
        for index in 0..<count {
            let fall = (time * speed / Double(size.height + length) + random(index, seed)).truncatingRemainder(dividingBy: 1)
            let y = CGFloat(fall) * (size.height + length) - length
            let x = CGFloat(random(index, seed + 1)) * (size.width + 40) - y * slant
            streaks.move(to: CGPoint(x: x, y: y))
            streaks.addLine(to: CGPoint(x: x - length * slant, y: y + length))
        }
        context.stroke(streaks, with: .color(Color(red: 0.78, green: 0.85, blue: 0.95).opacity(opacity)),
                       style: StrokeStyle(lineWidth: width, lineCap: .round))
    }
}
