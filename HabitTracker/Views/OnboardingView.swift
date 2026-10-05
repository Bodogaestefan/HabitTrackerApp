import SwiftUI
import SwiftData
import ImagePlayground

/// First-launch setup, one question per screen: what to work on, a few starter habits, the companion,
/// and reminders. It ends on the Pro offer, which can be dismissed.
struct OnboardingView: View {
    let onFinish: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.supportsImagePlayground) private var supportsImagePlayground
    @StateObject private var store = StoreService.shared

    @AppStorage(CompanionStore.nameKey, store: CompanionStore.defaults)
    private var companionName: String = ""
    @AppStorage(CompanionStore.timestampKey, store: CompanionStore.defaults)
    private var companionTimestamp: Double = 0

    private enum Step: Int, CaseIterable {
        case welcome, goals, habits, companion, reminders
    }

    @State private var step: Step = .welcome
    @State private var areas: Set<HabitTemplate.Area> = []
    @State private var chosen: Set<HabitTemplate> = []
    @State private var showingStudio = false
    @State private var showingPaywall = false

    /// Starting small works best, and it stays within the free plan.
    private let maxStarterHabits = 3

    var body: some View {
        VStack(spacing: 0) {
            if step != .welcome {
                progressHeader
            }

            Group {
                switch step {
                case .welcome: welcome
                case .goals: goals
                case .habits: habits
                case .companion: companion
                case .reminders: reminders
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .move(edge: .leading).combined(with: .opacity)))
            .id(step)

            actions
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .tint(Theme.mint)
        .sheet(isPresented: $showingStudio) { CompanionStudioView() }
        .sheet(isPresented: $showingPaywall, onDismiss: onFinish) { PaywallView() }
    }

    // MARK: - Steps

    private var welcome: some View {
        VStack(spacing: 24) {
            ZStack {
                MoodSceneView(mood: .energetic)
                Image(systemName: "checkmark")
                    .font(.system(size: 54, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 120, height: 120)
                    .background(Theme.mint, in: Circle())
                    .shadow(color: .black.opacity(0.15), radius: 16, y: 8)
            }
            .frame(height: 340)
            .padding(.horizontal)
            .padding(.top, 8)

            VStack(spacing: 12) {
                Text("Build habits that stick")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .multilineTextAlignment(.center)
                Text("Track the small things you do every day, with a companion that cheers when you show up and gets a little sad when you don't.")
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 28)
        }
    }

    private var goals: some View {
        StepPage(title: "What do you want to work on?", subtitle: "Pick one or more. This helps suggest your first habits.") {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(HabitTemplate.Area.allCases) { area in
                    let isOn = areas.contains(area)
                    Button {
                        if isOn { areas.remove(area) } else { areas.insert(area) }
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            Image(systemName: area.icon)
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(isOn ? .white : Theme.mint)
                                .frame(width: 44, height: 44)
                                .background(isOn ? Theme.mint : Theme.mint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            Text(area.title)
                                .font(.system(.headline, design: .rounded))
                            Text(area.subtitle)
                                .font(.system(.footnote, design: .rounded))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, minHeight: 130, alignment: .topLeading)
                        .padding(14)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(isOn ? Theme.mint : .clear, lineWidth: 2))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                    .sensoryFeedback(.selection, trigger: isOn)
                }
            }
        }
    }

    private var habits: some View {
        StepPage(title: "Pick your first habits", subtitle: "Starting small works best. Choose up to \(maxStarterHabits); you can change them anytime.") {
            VStack(spacing: 10) {
                ForEach(suggestedTemplates) { template in
                    let isOn = chosen.contains(template)
                    let isFull = !isOn && chosen.count >= maxStarterHabits
                    Button {
                        if isOn { chosen.remove(template) } else if !isFull { chosen.insert(template) }
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: template.icon)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(Theme.mint)
                                .frame(width: 38, height: 38)
                                .background(Theme.mint.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(template.name)
                                    .font(.system(.body, design: .rounded, weight: .semibold))
                                Text(template.detail)
                                    .font(.system(.footnote, design: .rounded))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                                .font(.title2)
                                .foregroundStyle(isOn ? Theme.mint : Color.secondary.opacity(0.4))
                        }
                        .padding(12)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .opacity(isFull ? 0.5 : 1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                    .sensoryFeedback(.selection, trigger: isOn)
                }
            }
        }
    }

    private var companion: some View {
        VStack(spacing: 24) {
            ZStack {
                MoodSceneView(mood: .content)
                if let artwork = companionArtwork {
                    LivingCompanionImage(image: artwork, mood: .content, isCutout: CompanionStore.isCutout, size: CGSize(width: 180, height: 170))
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 14)
                } else {
                    Image(systemName: "sparkles")
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(Theme.accentGradient)
                        .frame(width: 96, height: 96)
                        .background(.ultraThinMaterial, in: Circle())
                }
            }
            .frame(height: 300)
            .padding(.horizontal)
            .padding(.top, 8)

            VStack(spacing: 12) {
                Text(companionArtwork == nil ? "Meet your companion" : "Say hi to \(companionName)")
                    .font(.system(.title, design: .rounded, weight: .bold))
                    .multilineTextAlignment(.center)
                Text(companionMessage)
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 28)
        }
    }

    private var reminders: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 20)
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 52, weight: .semibold))
                .foregroundStyle(Theme.mint)
                .symbolEffect(.bounce, options: .repeat(2))
                .frame(width: 120, height: 120)
                .background(Theme.mint.opacity(0.12), in: Circle())
            VStack(spacing: 12) {
                Text("A nudge at the right time")
                    .font(.system(.title, design: .rounded, weight: .bold))
                    .multilineTextAlignment(.center)
                Text("Get a gentle reminder for a habit at the time you choose, only on the days it's planned.")
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 28)
            Spacer()
        }
    }

    // MARK: - Chrome

    private var progressHeader: some View {
        HStack(spacing: 12) {
            Button {
                withAnimation(.snappy) { step = Step(rawValue: step.rawValue - 1) ?? .welcome }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 36, height: 36)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")

            HStack(spacing: 6) {
                ForEach(Step.allCases.dropFirst(), id: \.self) { item in
                    Capsule()
                        .fill(item.rawValue <= step.rawValue ? Theme.mint : Color.secondary.opacity(0.2))
                        .frame(height: 5)
                }
            }
        }
        .padding(.horizontal)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private var actions: some View {
        VStack(spacing: 10) {
            Button(action: primaryAction) {
                Text(primaryTitle)
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(step == .companion && companionArtwork == nil && supportsImagePlayground ? AnyShapeStyle(Theme.accentGradient) : AnyShapeStyle(Theme.mint),
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(step == .goals && areas.isEmpty)
            .opacity(step == .goals && areas.isEmpty ? 0.5 : 1)

            if let secondaryTitle {
                Button(secondaryTitle, action: secondaryAction)
                    .font(.system(.subheadline, design: .rounded, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    private var primaryTitle: String {
        switch step {
        case .welcome: return "Get Started"
        case .goals: return "Continue"
        case .habits: return chosen.isEmpty ? "Skip for Now" : "Add \(chosen.count) \(chosen.count == 1 ? "Habit" : "Habits")"
        case .companion:
            if companionArtwork != nil || !supportsImagePlayground { return "Continue" }
            return "Create My Companion"
        case .reminders: return "Turn On Reminders"
        }
    }

    private var secondaryTitle: String? {
        switch step {
        case .companion where companionArtwork == nil && supportsImagePlayground: return "Maybe Later"
        case .reminders: return "Not Now"
        default: return nil
        }
    }

    private func primaryAction() {
        switch step {
        case .welcome, .goals:
            advance()
        case .habits:
            addChosenHabits()
            advance()
        case .companion:
            if companionArtwork == nil && supportsImagePlayground {
                showingStudio = true
            } else {
                advance()
            }
        case .reminders:
            Task {
                await NotificationManager.requestAuthorization()
                finish()
            }
        }
    }

    private func secondaryAction() {
        if step == .reminders {
            finish()
        } else {
            advance()
        }
    }

    private func advance() {
        guard let next = Step(rawValue: step.rawValue + 1) else { return }
        withAnimation(.snappy) { step = next }
    }

    private func finish() {
        if store.isPro {
            onFinish()
        } else {
            showingPaywall = true
        }
    }

    // MARK: - Data

    private var suggestedTemplates: [HabitTemplate] {
        let picked = HabitTemplate.all.filter { areas.contains($0.area) }
        return picked.isEmpty ? HabitTemplate.all : picked
    }

    private func addChosenHabits() {
        // Keep the template order so habits appear the way they were listed.
        for template in HabitTemplate.all where chosen.contains(template) {
            modelContext.insert(template.makeHabit())
        }
        chosen.removeAll()
        WidgetRefresher.reloadAll(after: modelContext)
    }

    private var companionArtwork: UIImage? {
        _ = companionTimestamp // re-read once the companion is created
        guard !companionName.isEmpty else { return nil }
        return CompanionStore.image(for: .content)
    }

    private var companionMessage: String {
        if companionArtwork != nil {
            return "\(companionName) will be on your home screen, celebrating your good days and keeping you company on the hard ones."
        }
        if supportsImagePlayground {
            return "Describe any character and Apple Intelligence brings it to life. It's happy when you keep your habits and a little sad when you don't."
        }
        return "Companions are drawn with Apple Intelligence, which isn't available on this iPhone. You can still build every habit."
    }
}

/// A titled onboarding page with scrolling content.
private struct StepPage<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(.system(.title, design: .rounded, weight: .bold))
                    Text(subtitle)
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                content
            }
            .padding()
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}
