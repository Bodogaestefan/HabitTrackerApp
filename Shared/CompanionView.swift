import SwiftUI
import UIKit

struct AnyViewModifier: ViewModifier {
    private let _body: (Content) -> AnyView
    init<M: ViewModifier>(_ modifier: M) {
        _body = { content in AnyView(content.modifier(modifier)) }
    }
    func body(content: Content) -> some View {
        _body(content)
    }
}

struct CompanionView: View {
    let species: CompanionSpecies
    let mood: CompanionMood
    var name: String = ""
    var colorScheme: CompanionColorScheme = .classic
    var size: CGFloat = 72
    /// Total habit logs; a rise makes the companion hop, a drop makes it droop.
    var activityCount: Int = 0

    @AppStorage("customCompanionAvatarTimestamp", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var avatarTimestamp: Double = 0
    @AppStorage("customCompanionMotto", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var storedCustomMotto: String = ""

    @State private var isBreathing = false
    @State private var sway: Double = 0
    @State private var sparklePhase = false
    /// The mood whose artwork is on screen. It trails `mood` slightly so the new face
    /// appears mid-reaction instead of popping in.
    @State private var artworkMood: CompanionMood?

    private var moodGradient: LinearGradient {
        colorScheme.gradient(for: mood)
    }

    private var displayLabel: String {
        name.trimmingCharacters(in: .whitespaces).isEmpty ? species.displayName : name
    }

    private var customImage: UIImage? {
        guard species == .custom else { return nil }
        _ = avatarTimestamp // ensure dependency tracking
        return CustomAvatarStore.loadAvatarImage(for: artworkMood ?? mood)
    }

    private var customMotto: String? {
        guard species == .custom else { return nil }
        return storedCustomMotto.isEmpty ? nil : storedCustomMotto
    }

    private struct EmberLayer: View {
        let size: CGFloat

        var body: some View {
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                ForEach(0..<6, id: \.self) { i in
                    let speed = 0.25 + Double(i % 3) * 0.07
                    let progress = (t * speed + Double(i) * 0.3).truncatingRemainder(dividingBy: 1)
                    Circle()
                        .fill(Color.orange.opacity(0.7 * (1 - progress)))
                        .frame(width: 4, height: 4)
                        .position(
                            x: size * (0.3 + CGFloat(i % 3) * 0.2),
                            y: size * (1.1 - progress * 0.9)
                        )
                }
            }
        }
    }

    private struct FrostLayer: View {
        let size: CGFloat

        var body: some View {
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                ForEach(0..<5, id: \.self) { i in
                    let speed = 0.15 + Double(i % 2) * 0.05
                    let progress = (t * speed + Double(i) * 0.4).truncatingRemainder(dividingBy: 1)
                    Image(systemName: "snowflake")
                        .font(.system(size: size * 0.07))
                        .foregroundStyle(.white.opacity(0.6 * (1 - progress)))
                        .position(
                            x: size * (0.2 + CGFloat(i % 4) * 0.18),
                            y: size * progress * 1.1
                        )
                }
            }
        }
    }

    private struct HolographicOverlay: ViewModifier {
        @State private var hueShift: Double = 0

        func body(content: Content) -> some View {
            content
                .hueRotation(.degrees(hueShift))
                .onAppear {
                    withAnimation(.linear(duration: 4).repeatForever(autoreverses: false)) {
                        hueShift = 360
                    }
                }
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                // Ambient glow puddle
                Circle()
                    .fill(moodGradient)
                    .opacity(0.18)
                    .frame(width: size * 1.9, height: size * 1.9)
                    .blur(radius: 14)

                // Ground shadow for a sense of weight/depth
                let avatar = customImage
                let isCutout = avatar != nil && CustomAvatarStore.isCutout
                Ellipse()
                    .fill(Color.black.opacity(0.18))
                    .frame(width: size * (isCutout ? 1.1 : 0.9), height: size * 0.18)
                    .blur(radius: 3)
                    .offset(y: size * (isCutout ? 0.94 : 0.62))
                    .scaleEffect(x: isBreathing ? 0.92 : 1.0)

                // The character itself
                Group {
                    if let avatar {
                        LivingCompanionImage(
                            image: avatar,
                            mood: artworkMood ?? mood,
                            isCutout: isCutout,
                            size: CGSize(width: size * 2.1, height: size * 1.95)
                        )
                    } else {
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
                    }
                }
                .opacity(mood == .lazy ? 0.95 : 1.0)
                .modifier(colorScheme.hasHolographicFlourish ? AnyViewModifier(HolographicOverlay()) : AnyViewModifier(EmptyModifier()))
                .modifier(CompanionReactions(mood: mood, activityCount: activityCount, size: size))
                if colorScheme.hasEmberFlourish { EmberLayer(size: size) }
                if colorScheme.hasFrostFlourish { FrostLayer(size: size) }

                if mood == .energetic {
                    SparkleBurst(active: sparklePhase, color: colorScheme.swatch)
                        .frame(width: size * 2, height: size * 2)
                }
                if mood == .lazy {
                    FloatingZs(size: size)
                }
            }
            .frame(width: size * 1.9, height: size * 1.9)

            VStack(spacing: 3) {
                Text("\(displayLabel) is \(mood.caption)")
                    .font(.system(.footnote, design: .rounded, weight: .medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                if let motto = customMotto, !motto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("“\(motto)”")
                        .font(.system(.caption2, design: .rounded, weight: .regular).italic())
                        .foregroundStyle(.secondary.opacity(0.85))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                }
            }
        }
        .onAppear { startIdleMotion() }
        .task(id: mood) {
            guard let shown = artworkMood, shown != mood else {
                artworkMood = mood
                return
            }
            // Swap faces once the hop / droop reaction is under way.
            guard (try? await Task.sleep(for: .milliseconds(200))) != nil else { return }
            artworkMood = mood
        }
        .task(id: mood) {
            guard mood == .energetic else { return }
            while (try? await Task.sleep(for: .seconds(1.8))) != nil {
                withAnimation(.easeOut(duration: 0.6)) { sparklePhase.toggle() }
            }
        }
    }

    private func startIdleMotion() {
        withAnimation(.easeInOut(duration: mood == .lazy ? 2.6 : 1.4).repeatForever(autoreverses: true)) {
            isBreathing = true
        }

        let swayAmount: Double = mood == .energetic ? 6 : 2.5
        withAnimation(.easeInOut(duration: mood == .lazy ? 3.2 : 1.8).repeatForever(autoreverses: true)) {
            sway = swayAmount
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
