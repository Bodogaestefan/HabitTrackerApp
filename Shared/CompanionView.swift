import SwiftUI
import UIKit

/// The AI companion on the home screen: its mood artwork brought to life, reacting to habit activity,
/// or an invitation to create one.
struct CompanionView: View {
    let mood: CompanionMood
    /// Total habit logs; a rise makes the companion hop, a drop makes it droop.
    var activityCount: Int = 0
    var size: CGFloat = 72

    @AppStorage(CompanionStore.timestampKey, store: CompanionStore.defaults)
    private var avatarTimestamp: Double = 0
    @AppStorage(CompanionStore.nameKey, store: CompanionStore.defaults)
    private var name: String = ""
    @AppStorage(CompanionStore.mottoKey, store: CompanionStore.defaults)
    private var motto: String = ""

    @State private var sparklePhase = false
    /// The mood whose artwork is on screen. It trails `mood` slightly so the new face
    /// appears mid-reaction instead of popping in.
    @State private var artworkMood: CompanionMood?

    private var artwork: UIImage? {
        _ = avatarTimestamp // re-read when the artwork is replaced
        return CompanionStore.image(for: artworkMood ?? mood)
    }

    var body: some View {
        if let artwork, !name.isEmpty {
            companion(artwork)
        } else {
            invitation
        }
    }

    private func companion(_ artwork: UIImage) -> some View {
        let isCutout = CompanionStore.isCutout
        return VStack(spacing: 8) {
            ZStack {
                // Ground shadow for a sense of weight
                Ellipse()
                    .fill(Color.black.opacity(0.18))
                    .frame(width: size * 1.1, height: size * 0.18)
                    .blur(radius: 3)
                    .offset(y: size * (isCutout ? 0.94 : 0.9))

                LivingCompanionImage(
                    image: artwork,
                    mood: artworkMood ?? mood,
                    isCutout: isCutout,
                    size: CGSize(width: size * 2.1, height: size * 1.95)
                )
                .modifier(CompanionReactions(mood: mood, activityCount: activityCount, size: size))

                if mood == .energetic {
                    SparkleBurst(active: sparklePhase)
                        .frame(width: size * 2.4, height: size * 2)
                        .allowsHitTesting(false)
                }
                if mood == .lazy {
                    FloatingZs(size: size)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: size * 1.9, height: size * 1.9)

            VStack(spacing: 3) {
                Text("\(name) is \(mood.caption)")
                    .font(.system(.footnote, design: .rounded, weight: .medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                if !motto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("“\(motto)”")
                        .font(.system(.caption2, design: .rounded).italic())
                        .foregroundStyle(.secondary.opacity(0.85))
                        .multilineTextAlignment(.center)
                }
            }
            // Keeps the caption readable over every mood scene, including the dark rainy one.
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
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

    private var invitation: some View {
        VStack(spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Theme.accentGradient)
                .frame(width: 64, height: 64)
                .background(.ultraThinMaterial, in: Circle())

            VStack(spacing: 2) {
                Text("Meet your companion")
                    .font(.system(.headline, design: .rounded))
                Text("Tap to create one with Apple Intelligence")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}

private struct SparkleBurst: View {
    let active: Bool

    private let positions: [(CGFloat, CGFloat)] = [(-0.7, -0.6), (0.65, -0.7), (0.75, 0.3), (-0.6, 0.5)]

    var body: some View {
        GeometryReader { proxy in
            ForEach(0..<positions.count, id: \.self) { i in
                Image(systemName: "sparkle")
                    .font(.system(size: proxy.size.width * 0.08))
                    .foregroundStyle(
                        LinearGradient(colors: [.white, Color(red: 1.0, green: 0.85, blue: 0.4)], startPoint: .top, endPoint: .bottom)
                    )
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
        .foregroundStyle(.white.opacity(0.8))
        .offset(x: size * 0.5, y: drift ? -size * 0.75 : -size * 0.55)
        .opacity(drift ? 0 : 1)
        .onAppear {
            withAnimation(.easeOut(duration: 2.2).repeatForever(autoreverses: false)) {
                drift = true
            }
        }
    }
}
