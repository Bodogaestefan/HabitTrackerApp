import SwiftUI

struct MoodSceneView: View {
    let mood: CompanionMood

    @State private var cloudDrift: CGFloat = 0
    @State private var sunPulse = false
    @State private var lightningFlash = false

    var body: some View {
        ZStack {
            skyGradient

            switch mood {
            case .energetic:
                SunLayer(pulse: sunPulse)
            case .content:
                CloudLayer(drift: cloudDrift)
            case .lazy:
                CloudLayer(drift: cloudDrift, stormy: true)
                RainLayer()
                if lightningFlash {
                    Color.white.opacity(0.22)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onAppear { startAnimations() }
    }

    private var skyGradient: LinearGradient {
        switch mood {
        case .energetic:
            return LinearGradient(
                colors: [Theme.mint.opacity(0.55), Theme.amber.opacity(0.35)],
                startPoint: .top, endPoint: .bottom
            )
        case .content:
            return LinearGradient(
                colors: [Theme.mint.opacity(0.22), Color(uiColor: .systemGray5)],
                startPoint: .top, endPoint: .bottom
            )
        case .lazy:
            return LinearGradient(
                colors: [Theme.mintDeep.opacity(0.35), Theme.coral.opacity(0.25)],
                startPoint: .top, endPoint: .bottom
            )
        }
    }

    private func startAnimations() {
        withAnimation(.linear(duration: 14).repeatForever(autoreverses: false)) {
            cloudDrift = 1
        }
        withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
            sunPulse = true
        }
        if mood == .lazy {
            scheduleLightning()
        }
    }

    private func scheduleLightning() {
        let delay = Double.random(in: 3...7)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            withAnimation(.easeOut(duration: 0.12)) { lightningFlash = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(.easeIn(duration: 0.35)) { lightningFlash = false }
            }
            scheduleLightning()
        }
    }
}

private struct SunLayer: View {
    let pulse: Bool

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                ForEach(0..<8, id: \.self) { i in
                    Rectangle()
                        .fill(Theme.amber.opacity(0.3))
                        .frame(width: 3, height: proxy.size.width * 0.16)
                        .offset(y: -proxy.size.width * 0.3)
                        .rotationEffect(.degrees(Double(i) * 45))
                }
                .scaleEffect(pulse ? 1.12 : 0.95)

                Circle()
                    .fill(RadialGradient(colors: [Theme.amber, Theme.mint.opacity(0.7)], center: .center, startRadius: 0, endRadius: proxy.size.width * 0.14))
                    .frame(width: proxy.size.width * 0.26, height: proxy.size.width * 0.26)
                    .scaleEffect(pulse ? 1.05 : 1.0)
            }
            .position(x: proxy.size.width * 0.78, y: proxy.size.height * 0.28)
        }
    }
}

private struct CloudLayer: View {
    let drift: CGFloat
    var stormy: Bool = false

    var body: some View {
        GeometryReader { proxy in
            ForEach(0..<3, id: \.self) { i in
                CloudShape()
                    .fill(stormy ? Color.white.opacity(0.28) : Color.white.opacity(0.7))
                    .frame(width: proxy.size.width * 0.4, height: proxy.size.width * 0.18)
                    .position(
                        x: cloudX(for: i, width: proxy.size.width, drift: drift),
                        y: proxy.size.height * [0.22, 0.4, 0.3][i]
                    )
            }
        }
    }

    private func cloudX(for index: Int, width: CGFloat, drift: CGFloat) -> CGFloat {
        let baseOffsets: [CGFloat] = [0.2, 0.6, 0.9]
        let raw = baseOffsets[index] + drift
        let wrapped = raw.truncatingRemainder(dividingBy: 1.4) - 0.2
        return wrapped * width
    }
}

private struct CloudShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addEllipse(in: CGRect(x: rect.minX, y: rect.midY - rect.height * 0.3, width: rect.width * 0.55, height: rect.height * 0.6))
        path.addEllipse(in: CGRect(x: rect.midX - rect.width * 0.2, y: rect.minY, width: rect.width * 0.6, height: rect.height * 0.75))
        path.addEllipse(in: CGRect(x: rect.midX, y: rect.midY - rect.height * 0.25, width: rect.width * 0.5, height: rect.height * 0.55))
        return path
    }
}

private struct RainLayer: View {
    private let dropCount = 18

    var body: some View {
        TimelineView(.animation) { timeline in
            GeometryReader { proxy in
                let t = timeline.date.timeIntervalSinceReferenceDate

                ForEach(0..<dropCount, id: \.self) { i in
                    let speed = 0.7 + Double(i % 5) * 0.08
                    let xFraction = CGFloat(i).truncatingRemainder(dividingBy: 9) / 9 + (i % 2 == 0 ? 0.04 : 0)
                    let fallProgress = (t * speed + Double(i) * 0.37).truncatingRemainder(dividingBy: 1)

                    Capsule()
                        .fill(Theme.mint.opacity(0.35))
                        .frame(width: 2, height: 16)
                        .rotationEffect(.degrees(8))
                        .position(
                            x: xFraction * proxy.size.width,
                            y: CGFloat(fallProgress) * (proxy.size.height + 20) - 10
                        )
                }
            }
        }
    }
}
