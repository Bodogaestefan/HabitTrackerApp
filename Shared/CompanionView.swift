import SwiftUI

struct CompanionView: View {
    let species: CompanionSpecies
    let mood: CompanionMood
    var name: String = ""
    var colorScheme: CompanionColorScheme = .classic
    var size: CGFloat = 72

    @State private var isBreathing = false
    @State private var sway: Double = 0
    @State private var sparklePhase = false

    private var moodGradient: LinearGradient {
        colorScheme.gradient(for: mood)
    }

    private var displayLabel: String {
        name.trimmingCharacters(in: .whitespaces).isEmpty ? species.displayName : name
    }

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                // Ambient glow puddle
                Circle()
                    .fill(moodGradient)
                    .opacity(0.18)
                    .frame(width: size * 1.9, height: size * 1.9)
                    .blur(radius: 14)

                // Ground shadow for a sense of weight/depth
                Ellipse()
                    .fill(Color.black.opacity(0.18))
                    .frame(width: size * 0.9, height: size * 0.18)
                    .blur(radius: 3)
                    .offset(y: size * 0.62)
                    .scaleEffect(x: isBreathing ? 0.92 : 1.0)

                // The character itself
                ZStack {
                    Image(systemName: species.symbolName)
                        .font(.system(size: size))
                        .foregroundStyle(.black.opacity(0.18))
                        .blur(radius: 6)
                        .offset(y: 4)

                    Image(systemName: species.symbolName)
                        .font(.system(size: size))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(moodGradient)

                    Image(systemName: species.symbolName)
                        .font(.system(size: size))
                        .foregroundStyle(
                            LinearGradient(colors: [.white.opacity(0.55), .clear, .clear], startPoint: .topLeading, endPoint: .center)
                        )
                        .blendMode(.overlay)
                }
                .scaleEffect(isBreathing ? 1.045 : 1.0)
                .rotationEffect(.degrees(sway))
                .opacity(mood == .lazy ? 0.95 : 1.0)

                if mood == .energetic {
                    SparkleBurst(active: sparklePhase, color: colorScheme.swatch)
                        .frame(width: size * 2, height: size * 2)
                }
                if mood == .lazy {
                    FloatingZs(size: size)
                }
            }
            .frame(width: size * 1.9, height: size * 1.9)

            Text("\(displayLabel) is \(mood.caption)")
                .font(.system(.footnote, design: .rounded, weight: .medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .onAppear { startIdleMotion() }
    }

    private func startIdleMotion() {
        withAnimation(.easeInOut(duration: mood == .lazy ? 2.6 : 1.4).repeatForever(autoreverses: true)) {
            isBreathing = true
        }

        let swayAmount: Double = mood == .energetic ? 6 : 2.5
        withAnimation(.easeInOut(duration: mood == .lazy ? 3.2 : 1.8).repeatForever(autoreverses: true)) {
            sway = swayAmount
        }

        if mood == .energetic {
            Timer.scheduledTimer(withTimeInterval: 1.8, repeats: true) { _ in
                withAnimation(.easeOut(duration: 0.6)) { sparklePhase.toggle() }
            }
        }
    }
}

private struct SparkleBurst: View {
    let active: Bool
    let color: LinearGradient

    private let positions: [(CGFloat, CGFloat)] = [(-0.7, -0.6), (0.65, -0.7), (0.75, 0.3), (-0.6, 0.5)]

    var body: some View {
        GeometryReader { proxy in
            ForEach(0..<positions.count, id: \.self) { i in
                Image(systemName: "sparkle")
                    .font(.system(size: proxy.size.width * 0.09))
                    .foregroundStyle(color)
                    .position(
                        x: proxy.size.width / 2 + positions[i].0 * proxy.size.width / 2,
                        y: proxy.size.height / 2 + positions[i].1 * proxy.size.height / 2
                    )
                    .opacity(active ? 1 : 0)
                    .scaleEffect(active ? 1 : 0.3)
                    .animation(.easeOut(duration: 0.6).delay(Double(i) * 0.1), value: active)
            }
        }
    }
}

private struct FloatingZs: View {
    let size: CGFloat
    @State private var drift = false

    var body: some View {
        HStack(spacing: 2) {
            Text("Z").font(.system(size: size * 0.16, weight: .bold))
            Text("z").font(.system(size: size * 0.12, weight: .bold))
        }
        .foregroundStyle(.secondary.opacity(0.7))
        .offset(x: size * 0.5, y: drift ? -size * 0.75 : -size * 0.55)
        .opacity(drift ? 0 : 1)
        .onAppear {
            withAnimation(.easeOut(duration: 2.2).repeatForever(autoreverses: false)) {
                drift = true
            }
        }
    }
}
