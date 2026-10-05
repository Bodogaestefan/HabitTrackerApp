import SwiftUI
import UIKit

/// AI-generated companion artwork brought to life. A Metal distortion shader
/// (`companionJelly` in CompanionShaders.metal) adds breathing, a sway that grows toward
/// the head and a soft jelly ripple, all anchored at the feet. Cut-out artwork moves as a
/// character; artwork that still has its background moves as a rounded card.
struct LivingCompanionImage: View {
    let image: UIImage
    let mood: CompanionMood
    let isCutout: Bool
    let size: CGSize

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let motion = Self.idleMotion(for: mood)
        let inset = max(size.width, size.height) * 0.1
        let animate = !reduceMotion

        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion)) { timeline in
            // Wrap hourly so the shader's Float clock keeps sub-millisecond precision.
            let time = Float(timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600))
            artwork
                .padding(inset)
                .visualEffect { content, proxy in
                    content.distortionEffect(
                        ShaderLibrary.companionJelly(
                            .float2(proxy.size),
                            .float(inset),
                            .float(time),
                            .float(motion.breath),
                            .float(motion.sway),
                            .float(motion.wobble),
                            .float(motion.tempo)
                        ),
                        maxSampleOffset: CGSize(width: inset, height: inset),
                        isEnabled: animate
                    )
                }
                .padding(-inset)
        }
    }

    @ViewBuilder
    private var artwork: some View {
        let picture = Image(uiImage: image).resizable().interpolation(.high)
        if isCutout {
            picture
                .scaledToFit()
                .saturation(Self.saturation(for: mood))
                .frame(width: size.width, height: size.height, alignment: .bottom)
                .shadow(color: .black.opacity(0.22), radius: 6, y: 4)
        } else {
            picture
                .scaledToFill()
                .saturation(Self.saturation(for: mood))
                .frame(width: size.width, height: size.height)
                .clipShape(RoundedRectangle(cornerRadius: size.width * 0.16, style: .continuous))
                .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
        }
    }

    /// A light color grade so the mood reads even before you notice the face: vivid when very happy, muted when sad.
    private static func saturation(for mood: CompanionMood) -> Double {
        switch mood {
        case .energetic: return 1.12
        case .content: return 1.0
        case .lazy: return 0.72
        }
    }

    private static func idleMotion(for mood: CompanionMood) -> (breath: Float, sway: Float, wobble: Float, tempo: Float) {
        switch mood {
        case .energetic: return (breath: 0.03, sway: 0.03, wobble: 0.008, tempo: 1.4)
        case .content: return (breath: 0.022, sway: 0.02, wobble: 0.005, tempo: 1.0)
        case .lazy: return (breath: 0.018, sway: 0.012, wobble: 0.002, tempo: 0.55)
        }
    }
}

/// A one-off reaction the companion plays on top of its idle motion.
nonisolated enum CompanionReaction {
    /// A habit was logged or the mood improved: hop.
    case celebrate
    /// A log was undone or the mood slumped: sag.
    case droop
    /// The companion was tapped: wiggle.
    case poke
}

/// The transform a reaction animates through. `lift` is a fraction of the companion's size
/// (negative is up); `squash` above 0 flattens it, below 0 stretches it.
nonisolated struct CompanionPose {
    var lift: Double = 0
    var tilt: Double = 0
    var squash: Double = 0
}

/// Plays hop / droop / wiggle reactions when habit activity or the mood changes, and when tapped.
struct CompanionReactions: ViewModifier {
    let mood: CompanionMood
    /// Total habit logs; a rise celebrates, a drop droops.
    let activityCount: Int
    let size: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reaction: CompanionReaction = .poke
    @State private var trigger = 0

    func body(content: Content) -> some View {
        let size = size
        content
            .keyframeAnimator(initialValue: CompanionPose(), trigger: trigger) { view, pose in
                view
                    .scaleEffect(x: 1 + pose.squash * 0.6, y: 1 - pose.squash, anchor: .bottom)
                    .rotationEffect(.degrees(pose.tilt), anchor: .bottom)
                    .offset(y: pose.lift * size)
            } keyframes: { _ in
                let beats = Self.choreography(for: reaction)
                KeyframeTrack(\.lift) {
                    for beat in beats.lift { CubicKeyframe(beat.value, duration: beat.duration) }
                }
                KeyframeTrack(\.tilt) {
                    for beat in beats.tilt { CubicKeyframe(beat.value, duration: beat.duration) }
                }
                KeyframeTrack(\.squash) {
                    for beat in beats.squash { CubicKeyframe(beat.value, duration: beat.duration) }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { play(.poke) }
            .onChange(of: activityCount) { old, new in
                play(new > old ? .celebrate : .droop)
            }
            .onChange(of: mood) { old, new in
                play(new.rank > old.rank ? .celebrate : .droop)
            }
    }

    private func play(_ next: CompanionReaction) {
        guard !reduceMotion else { return }
        reaction = next
        trigger += 1
    }

    private typealias Beat = (value: Double, duration: TimeInterval)

    private static func choreography(for reaction: CompanionReaction) -> (lift: [Beat], tilt: [Beat], squash: [Beat]) {
        switch reaction {
        case .celebrate:
            // Crouch, spring up stretched, land with a squash, then a little bounce.
            return (
                lift: [(0, 0.12), (-0.32, 0.22), (0, 0.2), (-0.08, 0.12), (0, 0.14)],
                tilt: [(0, 0.12), (-7, 0.14), (7, 0.18), (-3, 0.14), (0, 0.2)],
                squash: [(0.14, 0.12), (-0.1, 0.12), (0, 0.18), (0.12, 0.1), (-0.04, 0.12), (0, 0.16)]
            )
        case .droop:
            // Sag and lean, hold for a beat, then slowly straighten up.
            return (
                lift: [(0.04, 0.35), (0.04, 0.35), (0, 0.4)],
                tilt: [(-5, 0.35), (-3, 0.35), (0, 0.4)],
                squash: [(0.1, 0.35), (0.1, 0.35), (0, 0.4)]
            )
        case .poke:
            return (
                lift: [(-0.05, 0.08), (0, 0.12)],
                tilt: [(-10, 0.08), (8, 0.1), (-6, 0.1), (3, 0.1), (0, 0.14)],
                squash: [(0.1, 0.06), (-0.05, 0.1), (0, 0.16)]
            )
        }
    }
}
