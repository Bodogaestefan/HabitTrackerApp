import SwiftUI
import SwiftData

/// Chat with the Habit Coach about your goals and add the habits it suggests.
struct HabitCoachView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var habits: [Habit]
    @StateObject private var coach = HabitCoach()
    @StateObject private var store = StoreService.shared

    @State private var draft = ""
    @State private var showingPaywall = false
    @FocusState private var inputFocused: Bool

    private var existingNames: Set<String> {
        Set(habits.map { $0.name.lowercased() })
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if coach.messages.isEmpty {
                            welcome
                        }
                        ForEach(coach.messages) { message in
                            MessageView(
                                message: message,
                                isAdded: { existingNames.contains($0.name.lowercased()) },
                                onAdd: add
                            )
                            .id(message.id)
                        }
                    }
                    .padding()
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: coach.messages.last?.text) {
                    guard let last = coach.messages.last else { return }
                    withAnimation(.snappy) { proxy.scrollTo(last.id, anchor: .bottom) }
                }
                .onChange(of: coach.messages.last?.ideas.count) {
                    guard let last = coach.messages.last else { return }
                    withAnimation(.snappy) { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .safeAreaInset(edge: .bottom) { inputBar }
            .navigationTitle("Habit Coach")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                if !coach.messages.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            coach.startOver()
                        } label: {
                            Label("Start Over", systemImage: "arrow.counterclockwise")
                        }
                        .disabled(coach.isResponding)
                    }
                }
            }
            .tint(Theme.accent)
            .sheet(isPresented: $showingPaywall) { PaywallView() }
        }
    }

    // MARK: - Pieces

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: "wand.and.sparkles")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(Theme.accentGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                Text("What do you want to achieve?")
                    .font(.system(.title2, design: .rounded, weight: .bold))
                Text("Tell me a goal and I'll suggest small habits that get you there. Everything stays on your iPhone.")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            if let reason = coach.unavailableReason {
                Label(reason, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(.orange)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(HabitCoach.starterPrompts, id: \.self) { prompt in
                        Button {
                            send(prompt)
                        } label: {
                            HStack {
                                Text(prompt)
                                    .font(.system(.subheadline, design: .rounded, weight: .medium))
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Theme.accent)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.top, 8)
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Describe a goal…", text: $draft, axis: .vertical)
                .lineLimit(1...5)
                .focused($inputFocused)
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .submitLabel(.send)
                .onSubmit { send(draft) }

            Button {
                send(draft)
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(Theme.accentGradient, in: Circle())
                    .opacity(canSend ? 1 : 0.4)
            }
            .disabled(!canSend)
            .accessibilityLabel("Send")
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !coach.isResponding && coach.unavailableReason == nil
    }

    // MARK: - Actions

    private func send(_ text: String) {
        draft = ""
        Task { await coach.send(text, existingHabits: habits.map(\.name)) }
    }

    private func add(_ idea: HabitIdea) {
        guard !existingNames.contains(idea.name.lowercased()) else { return }
        guard store.isPro || habits.count < AppInfo.freeHabitLimit else {
            showingPaywall = true
            return
        }
        modelContext.insert(idea.makeHabit())
        WidgetRefresher.reloadAll(after: modelContext)
    }
}

// MARK: - Messages

private struct MessageView: View {
    let message: HabitCoach.Message
    let isAdded: (HabitIdea) -> Bool
    let onAdd: (HabitIdea) -> Void

    var body: some View {
        switch message.role {
        case .user:
            HStack {
                Spacer(minLength: 48)
                Text(message.text)
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Theme.accentGradient, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        case .coach:
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Group {
                        if message.text.isEmpty && message.isStreaming {
                            TypingIndicator()
                        } else {
                            Text(message.text)
                                .font(.system(.body, design: .rounded))
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    Spacer(minLength: 48)
                }
                ForEach(message.ideas) { idea in
                    IdeaCard(idea: idea, isAdded: isAdded(idea), isFinal: !message.isStreaming) { onAdd(idea) }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.snappy, value: message.ideas.count)
        }
    }
}

private struct IdeaCard: View {
    let idea: HabitIdea
    let isAdded: Bool
    let isFinal: Bool
    let onAdd: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: idea.symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.mint)
                .frame(width: 40, height: 40)
                .background(Theme.mint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(idea.name)
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                if !idea.reason.isEmpty {
                    Text(idea.reason)
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(idea.summary)
                    .font(.system(.caption, design: .rounded, weight: .medium))
                    .foregroundStyle(Theme.mintDeep)
            }

            Spacer(minLength: 0)

            Button(action: onAdd) {
                Label(isAdded ? "Added" : "Add", systemImage: isAdded ? "checkmark" : "plus")
                    .font(.system(.footnote, design: .rounded, weight: .semibold))
                    .labelStyle(.titleAndIcon)
                    .foregroundStyle(isAdded ? Theme.mintDeep : .white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(isAdded ? AnyShapeStyle(Theme.mint.opacity(0.15)) : AnyShapeStyle(Theme.mint), in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isAdded || !isFinal)
            .opacity(isFinal ? 1 : 0.4)
            .sensoryFeedback(.success, trigger: isAdded)
            .accessibilityLabel(isAdded ? "\(idea.name) added" : "Add \(idea.name)")
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct TypingIndicator: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { dot in
                    Circle()
                        .fill(Color.secondary)
                        .frame(width: 7, height: 7)
                        .opacity(0.35 + 0.65 * max(0, sin(t * 5 - Double(dot) * 0.8)))
                }
            }
            .frame(height: 20)
        }
        .accessibilityLabel("Coach is typing")
    }
}
