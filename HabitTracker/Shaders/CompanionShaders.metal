#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// Idle motion for companion artwork, anchored at the character's feet so it never slides around.
///
/// - inset:  transparent margin around the artwork that gives the motion room to move.
/// - breath: how far it stretches tall (and slims) on each inhale, as a fraction of its height.
/// - sway:   how far its head leans side to side, as a fraction of its width.
/// - wobble: strength of a soft jelly ripple that travels up the body.
/// - tempo:  overall speed; a sleepy companion moves slower than an energetic one.
[[ stitchable ]] float2 companionJelly(float2 position,
                                       float2 size,
                                       float inset,
                                       float time,
                                       float breath,
                                       float sway,
                                       float wobble,
                                       float tempo) {
    float2 body = max(size - 2.0 * inset, float2(1.0));
    float2 feet = float2(size.x * 0.5, size.y - inset);
    // 0 at the feet, 1 at the top of the head.
    float height = clamp((feet.y - position.y) / body.y, 0.0, 1.0);

    // Breathing: stretch upward from the feet while slimming a little, so it keeps its volume.
    float inhale = sin(time * 2.2 * tempo) * breath;
    float2 scale = float2(1.0 - inhale * 0.5, 1.0 + inhale);
    float2 source = feet + (position - feet) / scale;

    // Sway: feet stay planted, the head leans the most.
    float lean = sin(time * 1.4 * tempo) * sway * height * height;
    // Jelly: a small wave rolling up the body.
    float ripple = sin(time * 5.5 * tempo - height * 6.0) * wobble * height;
    source.x -= (lean + ripple) * body.x;

    return source;
}
