import SwiftUI
import UIKit
import ImagePlayground

/// Create, preview and edit the AI companion. Apple Intelligence designs it from a description,
/// then Image Playground draws it very happy, normal and sad.
struct CompanionStudioView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.supportsImagePlayground) private var supportsImagePlayground

    @StateObject private var designer = CharacterGenerationService.shared
    @StateObject private var artist = CharacterArtworkService.shared

    @State private var character: CustomCharacterData?
    @State private var artwork: CompanionArtwork?
    /// Poses shown as they're drawn, before the cut-out step finishes.
    @State private var draftPoses: [CompanionMood: UIImage] = [:]
    @State private var artworkChanged = false
    @State private var notice: String?
    @State private var promptText = ""
    @State private var creationTask: Task<Void, Never>?
    @State private var previewMood: CompanionMood = .energetic
    @State private var confirmingRemoval = false
    @State private var showingPaywall = false
    @StateObject private var store = StoreService.shared

    private let hasSavedCompanion: Bool

    init() {
        let manager = CustomCharacterManager.shared
        let saved = manager.loadCharacter()
        _character = State(initialValue: saved)
        _artwork = State(initialValue: saved == nil ? nil : manager.loadArtwork())
        hasSavedCompanion = saved != nil
    }

    private var isBusy: Bool { designer.isGenerating || artist.isWorking }

    private var canSave: Bool {
        guard let character, !isBusy else { return false }
        return !character.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    hero
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)

                describeSection

                if character != nil {
                    detailsSection
                }

                if hasSavedCompanion {
                    Section {
                        Button("Remove Companion", role: .destructive) {
                            confirmingRemoval = true
                        }
                        .disabled(isBusy)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(hasSavedCompanion ? "Your Companion" : "New Companion")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
            .confirmationDialog("Remove your companion?", isPresented: $confirmingRemoval, titleVisibility: .visible) {
                Button("Remove Companion", role: .destructive, action: removeCompanion)
            } message: {
                Text("Its artwork will be deleted. You can create a new companion any time.")
            }
            .tint(Theme.accent)
            .sheet(isPresented: $showingPaywall) { PaywallView() }
            .onDisappear { creationTask?.cancel() }
        }
    }

    // MARK: - Preview

    private var hero: some View {
        VStack(spacing: 14) {
            ZStack {
                MoodSceneView(mood: previewMood)
                stage
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 12)
                if isBusy {
                    statusChip
                        .frame(maxHeight: .infinity, alignment: .top)
                        .padding(.top, 12)
                }
            }
            .frame(height: 250)

            if let character {
                VStack(spacing: 3) {
                    Text(character.name.isEmpty ? "Unnamed" : character.name)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                    if !character.speciesTitle.isEmpty {
                        Text(character.speciesTitle)
                            .font(.system(.subheadline, design: .rounded, weight: .medium))
                            .foregroundStyle(Theme.accent)
                    }
                    if !character.motto.isEmpty {
                        Text("“\(character.motto)”")
                            .font(.system(.footnote, design: .rounded).italic())
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.top, 2)
                    }
                }
                .padding(.horizontal)

                Picker("Mood", selection: $previewMood) {
                    ForEach([CompanionMood.energetic, .content, .lazy], id: \.self) { mood in
                        Text(mood.title).tag(mood)
                    }
                }
                .pickerStyle(.segmented)
            }

            if let notice {
                Label(notice, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var stage: some View {
        if let image = poseImage(for: previewMood) ?? poseImage(for: .content) {
            LivingCompanionImage(
                image: image,
                mood: previewMood,
                isCutout: !artist.isWorking && artwork?.isCutout == true,
                size: CGSize(width: 180, height: 170)
            )
            .modifier(CompanionReactions(mood: previewMood, activityCount: 0, size: 76))
        } else if !isBusy {
            VStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(Theme.accentGradient)
                    .frame(width: 60, height: 60)
                    .background(.ultraThinMaterial, in: Circle())
                Text(supportsImagePlayground ? "Your companion will appear here" : "Image Playground isn't available on this device")
                    .font(.system(.subheadline, design: .rounded, weight: .medium))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .padding(.horizontal, 24)
            }
            .padding(.bottom, 50)
        }
    }

    private var statusChip: some View {
        HStack(spacing: 8) {
            ProgressView()
            Text(progressLabel)
                .font(.system(.footnote, design: .rounded, weight: .semibold))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
    }

    private var progressLabel: String {
        switch artist.step {
        case .drawing(let mood, let attempt):
            let number = (CharacterArtworkService.drawingOrder.firstIndex(of: mood) ?? 0) + 1
            let pose = "\(mood.title.lowercased()) pose \(number)/\(CharacterArtworkService.drawingOrder.count)"
            return attempt == 1 ? "Drawing \(pose)" : "Redrawing \(pose), try \(attempt)"
        case .checking(let mood):
            return "Checking the \(mood.title.lowercased()) pose"
        case .bringingToLife:
            return "Bringing it to life"
        case .idle:
            return "Designing your companion"
        }
    }

    /// The pose to show for a mood: the live draft while drawing, otherwise the finished artwork.
    private func poseImage(for mood: CompanionMood) -> UIImage? {
        artist.isWorking ? draftPoses[mood] : artwork?.pose(for: mood)
    }

    // MARK: - Describe

    private var describeSection: some View {
        Section {
            TextField("A tiny cloud dragon who loves sunrise runs", text: $promptText, axis: .vertical)
                .lineLimit(3...6)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(CharacterGenerationService.suggestedPrompts, id: \.self) { idea in
                        Button {
                            promptText = idea
                        } label: {
                            Text(idea)
                                .font(.system(.footnote, design: .rounded, weight: .medium))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 0))

            Button(action: createCompanion) {
                Label(character == nil ? "Create Companion" : "Create New Companion", systemImage: needsProForChanges ? "crown.fill" : "wand.and.stars")
                    .font(.system(.body, design: .rounded, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(Theme.accentGradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .opacity(isBusy || promptIsEmpty ? 0.5 : 1)
            }
            .buttonStyle(.plain)
            .disabled(isBusy || promptIsEmpty)
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 12, trailing: 16))
        } header: {
            Text("Describe your companion")
        } footer: {
            Text("Apple Intelligence designs it on your device, then draws it very happy, normal and sad so it can react to your habits.")
        }
    }

    private var promptIsEmpty: Bool {
        promptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: - Details

    private var detailsSection: some View {
        Section {
            LabeledContent("Name") {
                TextField("Name", text: detail(\.name))
                    .multilineTextAlignment(.trailing)
            }
            LabeledContent("Species") {
                TextField("Species", text: detail(\.speciesTitle))
                    .multilineTextAlignment(.trailing)
            }
            LabeledContent("Is a") {
                TextField("e.g. snake plant", text: detail(\.subject))
                    .multilineTextAlignment(.trailing)
            }
            TextField("Motto", text: detail(\.motto), axis: .vertical)
                .lineLimit(1...3)
            VStack(alignment: .leading, spacing: 4) {
                Text("Look")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                TextField("Body shape, colors, signature features", text: detail(\.appearance), axis: .vertical)
                    .lineLimit(2...5)
            }
            Button {
                redrawArtwork()
            } label: {
                Label("Redraw Artwork", systemImage: needsProForChanges ? "crown.fill" : "paintbrush.pointed")
            }
            .disabled(isBusy || !supportsImagePlayground)
        } header: {
            Text("Details")
        } footer: {
            Text("\u{201C}Is a\u{201D} and the look are used to draw every mood. If the drawing shows the wrong thing, correct them and redraw.")
        }
    }

    private func detail(_ keyPath: WritableKeyPath<CustomCharacterData, String>) -> Binding<String> {
        Binding(
            get: { character?[keyPath: keyPath] ?? "" },
            set: { character?[keyPath: keyPath] = $0 }
        )
    }

    // MARK: - Actions

    /// Creating your first companion is free; recreating or redrawing a saved one is part of Pro.
    private var needsProForChanges: Bool {
        hasSavedCompanion && !store.isPro
    }

    private func createCompanion() {
        guard !needsProForChanges else {
            showingPaywall = true
            return
        }
        creationTask?.cancel()
        creationTask = Task {
            let designed = await designer.generateCharacter(from: promptText)
            guard !Task.isCancelled else { return }
            notice = designer.fallbackNote
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) {
                character = designed
                // The previous artwork belongs to a different character.
                artwork = nil
                artworkChanged = true
            }
            await drawArtwork()
        }
    }

    private func redrawArtwork() {
        guard !needsProForChanges else {
            showingPaywall = true
            return
        }
        creationTask?.cancel()
        creationTask = Task { await drawArtwork() }
    }

    private func drawArtwork() async {
        guard let character else { return }
        guard supportsImagePlayground else {
            notice = "Image Playground isn't available on this device, so your companion can't be drawn."
            return
        }
        notice = designer.fallbackNote
        draftPoses = [:]
        do {
            let result = try await artist.drawArtwork(for: character) { mood, image in
                withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) {
                    draftPoses[mood] = image
                    previewMood = mood
                }
            }
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) {
                artwork = result
                artworkChanged = true
                previewMood = .energetic
            }
            notice = Self.notice(for: result) ?? designer.fallbackNote
        } catch {
            notice = CharacterArtworkService.message(for: error)
        }
        draftPoses = [:]
    }

    private static func notice(for artwork: CompanionArtwork) -> String? {
        func names(_ moods: Set<CompanionMood>) -> String {
            CharacterArtworkService.drawingOrder
                .filter(moods.contains)
                .map { $0.title.lowercased() }
                .joined(separator: " and ")
        }
        if !artwork.missingMoods.isEmpty {
            return "The \(names(artwork.missingMoods)) pose couldn't be drawn, so it uses the normal pose. Try Redraw Artwork."
        }
        if !artwork.unconfirmedMoods.isEmpty {
            return "The \(names(artwork.unconfirmedMoods)) pose didn't come out clearly, so the closest attempt is used. Try Redraw Artwork."
        }
        return nil
    }

    private func save() {
        guard var character else { return }
        character.name = character.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let manager = CustomCharacterManager.shared
        manager.save(character: character)
        if artworkChanged {
            if let artwork {
                manager.saveArtwork(artwork)
            } else {
                manager.deleteArtwork()
            }
        }
        WidgetRefresher.reloadAll()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss()
    }

    private func removeCompanion() {
        CustomCharacterManager.shared.deleteCharacter()
        WidgetRefresher.reloadAll()
        dismiss()
    }
}
