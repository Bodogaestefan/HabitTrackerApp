import SwiftUI
import UIKit

/// AI-generated companion artwork brought to life with idle motion that reads as a living character:
/// asymmetric breathing with a belly swell, an irregular weight shift where the head follows the hips,
/// and mood body language (a springy bounce when very happy, a slower slumped posture when sad).
///
/// The motion runs in a Metal distortion shader (`companionIdle` in CompanionShaders.metal) anchored at
/// the feet. Its speeds are integrated over time and its strengths eased toward each mood, so mood changes
/// blend smoothly instead of jumping. Cut-out artwork moves as a character; artwork that still has its
/// background moves as a rounded card.
struct LivingCompanionImage: View {
    let image: UIImage
    let mood: CompanionMood
    let isCutout: Bool
    let size: CGSize
    /// The same pose with the eyes closed. When provided, the companion blinks every few seconds.
    var blinkImage: UIImage? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var clock = IdleClock()

    var body: some View {
        let inset = max(size.width, size.height) * 0.1
        let animate = !reduceMotion
        let target = IdleMotion(mood: mood)

        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion)) { timeline in
            let frame = clock.advance(to: timeline.date, toward: target)
            artwork(frame.eyesClosed ? blinkImage ?? image : image)
                .padding(inset)
                .visualEffect { content, proxy in
                    content.distortionEffect(
                        ShaderLibrary.companionIdle(
                            .float2(proxy.size),
                            .float(inset),
                            .float(frame.breathPhase),
                            .float(frame.motion.breathAmp),
                            .float(frame.motion.bellyAmp),
                            .float(frame.swayPhaseA),
                            .float(frame.swayPhaseB),
                            .float(frame.motion.swayAmp),
                            .float(frame.motion.swayLag),
                            .float(frame.motion.slump),
                            .float(frame.bob)
                        ),
                        maxSampleOffset: CGSize(width: inset, height: inset),
                        isEnabled: animate
                    )
                }
                .padding(-inset)
        }
    }

    @ViewBuilder
    private func artwork(_ image: UIImage) -> some View {
        let picture = Image(uiImage: image).resizable().interpolation(.high)
        if isCutout {
            picture
                .scaledToFit()
                .saturation(Self.saturation(for: mood))
                .frame(width: size.width, height: size.height, alignment: .bottom)
                .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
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
}

/// The idle motion settings for a mood.
nonisolated struct IdleMotion {
    /// Breaths per second.
    var breathRate: Double
    var breathAmp: Double
    var bellyAmp: Double
    /// Weight-shift cycles per second.
    var swayRate: Double
    var swayAmp: Double
    var swayLag: Double
    var slump: Double
    /// How high it bounces on its toes, as a fraction of its height. Only when very happy.
    var bobAmp: Double

    init(mood: CompanionMood) {
        switch mood {
        case .energetic:
            self.init(breathRate: 0.42, breathAmp: 0.022, bellyAmp: 0.025, swayRate: 0.3, swayAmp: 0.026, swayLag: 0.7, slump: 0, bobAmp: 0.014)
        case .content:
            self.init(breathRate: 0.27, breathAmp: 0.018, bellyAmp: 0.02, swayRate: 0.16, swayAmp: 0.018, swayLag: 0.6, slump: 0, bobAmp: 0)
        case .lazy:
            self.init(breathRate: 0.19, breathAmp: 0.024, bellyAmp: 0.018, swayRate: 0.1, swayAmp: 0.011, swayLag: 0.5, slump: 1, bobAmp: 0)
        }
    }

    init(breathRate: Double, breathAmp: Double, bellyAmp: Double, swayRate: Double, swayAmp: Double, swayLag: Double, slump: Double, bobAmp: Double) {
        self.breathRate = breathRate
        self.breathAmp = breathAmp
        self.bellyAmp = bellyAmp
        self.swayRate = swayRate
        self.swayAmp = swayAmp
        self.swayLag = swayLag
        self.slump = slump
        self.bobAmp = bobAmp
    }

    func blended(toward target: IdleMotion, by amount: Double) -> IdleMotion {
        func mix(_ a: Double, _ b: Double) -> Double { a + (b - a) * amount }
        return IdleMotion(
            breathRate: mix(breathRate, target.breathRate),
            breathAmp: mix(breathAmp, target.breathAmp),
            bellyAmp: mix(bellyAmp, target.bellyAmp),
            swayRate: mix(swayRate, target.swayRate),
            swayAmp: mix(swayAmp, target.swayAmp),
            swayLag: mix(swayLag, target.swayLag),
            slump: mix(slump, target.slump),
            bobAmp: mix(bobAmp, target.bobAmp)
        )
    }
}

/// Keeps the idle motion continuous. Cycles advance by their current speed each frame rather than being
/// computed from the clock, so a change of speed never makes the character jump, and the settings ease
/// toward the current mood over about a second.
private final class IdleClock {
    struct Frame {
        let motion: IdleMotion
        let breathPhase: Double
        let swayPhaseA: Double
        let swayPhaseB: Double
        let bob: Double
        let eyesClosed: Bool
    }

    private var last: Date?
    private var motion: IdleMotion?
    private var breathPhase = 0.0
    // Start at random points so two companions on screen never move in lockstep.
    private var swayPhaseA = Double.random(in: 0..<(2 * .pi))
    private var swayPhaseB = Double.random(in: 0..<(2 * .pi))
    private var bouncePhase = 0.0
    private var nextBlink = Date.now.addingTimeInterval(Double.random(in: 1.5...4))
    private var blinkEnds = Date.distantPast
    private var pendingDoubleBlink = false

    func advance(to date: Date, toward target: IdleMotion) -> Frame {
        // Clamp the step so returning to the screen after a pause doesn't fast-forward.
        let dt = min(max(date.timeIntervalSince(last ?? date), 0), 1.0 / 20.0)
        last = date

        let current = (motion ?? target).blended(toward: target, by: 1 - exp(-dt / 0.45))
        motion = current

        let turn = 2 * Double.pi
        breathPhase = (breathPhase + dt * current.breathRate * turn).truncatingRemainder(dividingBy: turn)
        swayPhaseA = (swayPhaseA + dt * current.swayRate * turn).truncatingRemainder(dividingBy: turn)
        swayPhaseB = (swayPhaseB + dt * current.swayRate * 1.7 * turn).truncatingRemainder(dividingBy: turn)
        // The bounce runs twice per breath: quick little springs off the ground.
        bouncePhase = (bouncePhase + dt * current.breathRate * 2 * .pi * 2).truncatingRemainder(dividingBy: turn)
        let bob = current.bobAmp * pow(abs(sin(bouncePhase / 2)), 1.5)

        return Frame(motion: current, breathPhase: breathPhase, swayPhaseA: swayPhaseA, swayPhaseB: swayPhaseB, bob: bob,
                     eyesClosed: eyesClosed(at: date))
    }

    /// Blinks at irregular intervals of a few seconds, sometimes twice in quick succession, like people do.
    private func eyesClosed(at date: Date) -> Bool {
        if date >= nextBlink {
            blinkEnds = date.addingTimeInterval(0.12)
            if pendingDoubleBlink {
                pendingDoubleBlink = false
                nextBlink = date.addingTimeInterval(Double.random(in: 2.5...6))
            } else if Double.random(in: 0...1) < 0.2 {
                pendingDoubleBlink = true
                nextBlink = date.addingTimeInterval(0.28)
            } else {
                nextBlink = date.addingTimeInterval(Double.random(in: 2.5...6))
            }
        }
        return date < blinkEnds
    }
}

// MARK: - Reactions

/// A one-off movement the companion plays on top of its idle motion.
nonisolated enum CompanionReaction {
    /// A habit was logged or the mood improved: a full jump with anticipation and landing.
    case celebrate
    /// A log was undone or the mood slumped: sag and slowly recover.
    case droop
    /// The companion was tapped: a startled stretch, then a giggly little shake.
    case poke
    /// Idle, very happy: a small spontaneous hop.
    case hop
    /// Idle, normal: a glance to one side and back.
    case lookAround
    /// Idle, sad: a deep sigh.
    case sigh
}

/// The transform a reaction animates through. `lift` is a fraction of the companion's size (negative is up),
/// `lean` bends it sideways from the feet (fraction of its height at the top), and `squash` above 0 flattens it
/// while below 0 stretches it.
nonisolated struct CompanionPose {
    var lift: Double = 0
    var lean: Double = 0
    var squash: Double = 0
}

/// Leans a view from its bottom edge, like a body bending at the feet, without tilting the feet themselves.
nonisolated struct LeanEffect: GeometryEffect {
    var amount: Double

    var animatableData: Double {
        get { amount }
        set { amount = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(a: 1, b: 0, c: -amount, d: 1, tx: amount * size.height, ty: 0))
    }
}

/// Plays reactions when habit activity or the mood changes and when tapped, plus occasional idle actions
/// that fit the mood. Also draws the ground shadow, which shrinks as the companion leaves the ground.
struct CompanionReactions: ViewModifier {
    let mood: CompanionMood
    /// Total habit logs; a rise celebrates, a drop droops.
    let activityCount: Int
    let size: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reaction: CompanionReaction = .poke
    @State private var trigger = 0
    @State private var lastReaction = Date.distantPast

    func body(content: Content) -> some View {
        let size = size
        content
            .keyframeAnimator(initialValue: CompanionPose(), trigger: trigger) { view, pose in
                let airborne = min(max(-pose.lift, 0) / 0.3, 1)
                view
                    .modifier(LeanEffect(amount: pose.lean))
                    .scaleEffect(x: 1 + pose.squash * 0.6, y: 1 - pose.squash, anchor: .bottom)
                    .offset(y: pose.lift * size)
                    .background(alignment: .bottom) {
                        // Stays on the ground: smaller and fainter in the air, wider on landing.
                        Ellipse()
                            .fill(Color.black.opacity(0.2 * (1 - 0.55 * airborne)))
                            .frame(width: size * 1.15, height: size * 0.16)
                            .scaleEffect(x: 1 - 0.35 * airborne + 0.5 * max(pose.squash, 0), y: 1 - 0.3 * airborne)
                            .blur(radius: 3)
                            .offset(y: size * 0.07)
                    }
            } keyframes: { _ in
                let moves = Self.choreography(for: reaction)
                KeyframeTrack(\.lift) {
                    for beat in moves.lift {
                        if let spring = beat.spring {
                            SpringKeyframe(beat.value, duration: beat.duration, spring: spring)
                        } else {
                            CubicKeyframe(beat.value, duration: beat.duration)
                        }
                    }
                }
                KeyframeTrack(\.lean) {
                    for beat in moves.lean {
                        if let spring = beat.spring {
                            SpringKeyframe(beat.value, duration: beat.duration, spring: spring)
                        } else {
                            CubicKeyframe(beat.value, duration: beat.duration)
                        }
                    }
                }
                KeyframeTrack(\.squash) {
                    for beat in moves.squash {
                        if let spring = beat.spring {
                            SpringKeyframe(beat.value, duration: beat.duration, spring: spring)
                        } else {
                            CubicKeyframe(beat.value, duration: beat.duration)
                        }
                    }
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
            .task(id: mood) {
                // Every so often, a small action that fits the mood, so it never looks like a loop.
                while (try? await Task.sleep(for: .seconds(Double.random(in: 6...12)))) != nil {
                    if Date.now.timeIntervalSince(lastReaction) > 5 {
                        play(Self.idleAction(for: mood))
                    }
                }
            }
    }

    private func play(_ next: CompanionReaction) {
        guard !reduceMotion else { return }
        reaction = next
        lastReaction = .now
        trigger += 1
    }

    private static func idleAction(for mood: CompanionMood) -> CompanionReaction {
        switch mood {
        case .energetic: return .hop
        case .content: return .lookAround
        case .lazy: return .sigh
        }
    }

    /// One step of a movement: eased to a value, or settled there with a spring for natural overshoot.
    private struct Beat {
        let value: Double
        let duration: TimeInterval
        var spring: Spring? = nil

        static func ease(_ value: Double, _ duration: TimeInterval) -> Beat {
            Beat(value: value, duration: duration)
        }

        static func settle(_ value: Double, _ duration: TimeInterval, bounce: Double = 0.35) -> Beat {
            Beat(value: value, duration: duration, spring: Spring(duration: duration, bounce: bounce))
        }
    }

    private static func choreography(for reaction: CompanionReaction) -> (lift: [Beat], lean: [Beat], squash: [Beat]) {
        switch reaction {
        case .celebrate:
            // Crouch, spring up stretched with a slight lean, land with a squash, a small rebound, settle.
            return (
                lift: [.ease(0, 0.14), .ease(-0.3, 0.2), .ease(0, 0.17), .ease(-0.06, 0.12), .ease(0, 0.12), .settle(0, 0.3)],
                lean: [.ease(0, 0.14), .ease(0.05, 0.2), .ease(-0.025, 0.25), .settle(0, 0.7, bounce: 0.25)],
                squash: [.ease(0.14, 0.14), .ease(-0.1, 0.1), .ease(0, 0.27), .ease(0.13, 0.07), .settle(0, 0.55, bounce: 0.45)]
            )
        case .droop:
            // Sag sideways under an invisible weight, hold, then slowly straighten.
            return (
                lift: [.ease(0.02, 0.5), .ease(0.02, 0.5), .settle(0, 0.9, bounce: 0.1)],
                lean: [.ease(0.035, 0.6), .ease(0.03, 0.4), .settle(0, 1.0, bounce: 0.1)],
                squash: [.ease(0.09, 0.5), .ease(0.09, 0.5), .settle(0, 0.9, bounce: 0.15)]
            )
        case .poke:
            // A startled stretch, then a quick giggly shake that settles.
            return (
                lift: [.ease(-0.05, 0.08), .settle(0, 0.5, bounce: 0.4)],
                lean: [.ease(0, 0.08), .ease(0.035, 0.08), .ease(-0.03, 0.09), .ease(0.018, 0.09), .settle(0, 0.5, bounce: 0.3)],
                squash: [.ease(-0.09, 0.08), .settle(0, 0.6, bounce: 0.55)]
            )
        case .hop:
            return (
                lift: [.ease(0, 0.1), .ease(-0.13, 0.16), .ease(0, 0.14), .settle(0, 0.3)],
                lean: [.ease(0, 0.1), .ease(0.02, 0.16), .settle(0, 0.5, bounce: 0.3)],
                squash: [.ease(0.07, 0.1), .ease(-0.05, 0.1), .ease(0, 0.2), .ease(0.07, 0.06), .settle(0, 0.45, bounce: 0.45)]
            )
        case .lookAround:
            // Lean one way as if glancing, pause, lean the other way, come back.
            let side: Double = Bool.random() ? 1 : -1
            return (
                lift: [.ease(0, 0.1)],
                lean: [.ease(0.03 * side, 0.7), .ease(0.03 * side, 0.9), .ease(-0.022 * side, 0.9), .ease(-0.022 * side, 0.6), .settle(0, 0.9, bounce: 0.15)],
                squash: [.ease(0, 0.1)]
            )
        case .sigh:
            // A slow inhale that lifts the body, then a long exhale that sinks it.
            return (
                lift: [.ease(-0.015, 0.9), .ease(0.015, 1.3), .settle(0, 1.2, bounce: 0.05)],
                lean: [.ease(0, 0.9), .ease(0.015, 1.3), .settle(0, 1.2, bounce: 0.05)],
                squash: [.ease(-0.04, 0.9), .ease(0.07, 1.3), .ease(0.07, 0.5), .settle(0, 1.2, bounce: 0.05)]
            )
        }
    }
}
