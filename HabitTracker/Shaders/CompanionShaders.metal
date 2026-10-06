#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// Breath shape over one cycle (0 = exhaled, 1 = full breath). The inhale takes 40% of the cycle and the
/// exhale the rest, each eased, the way real breathing is quicker in than out.
static float breathCurve(float phase) {
    float x = fract(phase / (2.0 * M_PI_F));
    return x < 0.4 ? smoothstep(0.0, 0.4, x) : 1.0 - smoothstep(0.4, 1.0, x);
}

/// Idle motion for companion artwork, anchored at the character's feet so it never slides around.
/// Every value is driven from Swift (`LivingCompanionImage`), which blends them smoothly between moods.
///
/// - inset:       transparent margin around the artwork that gives the motion room.
/// - breathPhase: breathing cycle position in radians.
/// - breathAmp:   how much taller the body gets at the top of a breath (fraction of its height).
/// - bellyAmp:    how much the middle of the body swells on the inhale (fraction of its width).
/// - swayPhaseA/B: two slow, unrelated cycles whose mix gives an irregular, natural weight shift.
/// - swayAmp:     how far the head travels sideways (fraction of the body width).
/// - swayLag:     how far behind the hips the head follows, in radians of the sway cycle.
/// - slump:       0 to 1; a sad, slightly lowered posture.
/// - bob:         how high the body currently rises off the ground (fraction of its height).
[[ stitchable ]] float2 companionIdle(float2 position,
                                      float2 size,
                                      float inset,
                                      float breathPhase,
                                      float breathAmp,
                                      float bellyAmp,
                                      float swayPhaseA,
                                      float swayPhaseB,
                                      float swayAmp,
                                      float swayLag,
                                      float slump,
                                      float bob) {
    float2 body = max(size - 2.0 * inset, float2(1.0));
    float2 feet = float2(size.x * 0.5, size.y - inset);

    // Bob: the whole character rises a little, as if bouncing on its toes.
    float2 p = position;
    p.y += bob * body.y;

    // 0 at the feet, 1 at the top of the head.
    float h = clamp((feet.y - p.y) / body.y, 0.0, 1.0);
    float breath = breathCurve(breathPhase);

    // Breathing: grow taller from the feet; the middle swells while the body slims overall to keep its volume.
    float stretch = 1.0 + breathAmp * breath;
    float sy = stretch * (1.0 - 0.04 * slump);
    float bulge = sin(M_PI_F * h);
    float sx = (1.0 + bellyAmp * breath * bulge) / sqrt(stretch);

    float2 source;
    source.y = feet.y + (p.y - feet.y) / sy;
    source.x = feet.x + (p.x - feet.x) / sx;

    // Weight shift: the hips lead and the head follows a moment later, bending gently rather than rocking.
    float lean = 0.65 * sin(swayPhaseA - swayLag * h) + 0.35 * sin(swayPhaseB - 1.7 * swayLag * h);
    source.x -= swayAmp * lean * pow(h, 1.5) * body.x;

    return source;
}
