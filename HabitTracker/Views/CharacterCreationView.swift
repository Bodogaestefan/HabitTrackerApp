import SwiftUI
import UIKit
import ImagePlayground

struct CharacterCreationView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.supportsImagePlayground) private var supportsImagePlayground
    @AppStorage("companionSpecies", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var speciesRaw: String = CompanionSpecies.cat.rawValue
    @AppStorage("companionName", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var activeCompanionName: String = ""
    @AppStorage("companionColorScheme", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var activeColorSchemeRaw: String = CompanionColorScheme.classic.rawValue

    @StateObject private var generator = CharacterGenerationService.shared
    @StateObject private var artist = CharacterArtworkService.shared

    @State private var promptText: String = ""
    @State private var generatedCharacter: CustomCharacterData = CustomCharacterManager.shared.loadCustomCharacter()
    @State private var artwork: CompanionArtwork? = CustomCharacterManager.shared.loadArtwork()
    /// Poses shown as they're drawn, before the cut-out step finishes.
    @State private var draftPoses: [CompanionMood: UIImage] = [:]
    @State private var artworkChanged = false
    @State private var artworkError: String?
    @State private var creationTask: Task<Void, Never>?
    @State private var previewMood: CompanionMood = .energetic

    private var isBusy: Bool { generator.isGenerating || artist.isWorking }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Apple Intelligence Header Banner
                    aiHeaderBanner

                    // Prompt Input Card
                    promptInputSection

                    // Animated Mood Artwork Preview
                    artworkPreviewSection

                    // Customization Form
                    customizationSection

                    // Save Action Button
                    Button {
                        saveAndAdoptCharacter()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "sparkles")
                            Text("Save & Set as Active Companion")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            LinearGradient(
                                colors: [Theme.mint, Color.blue, Color.purple],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: Theme.mint.opacity(0.3), radius: 8, y: 4)
                        .opacity(isBusy ? 0.5 : 1)
                    }
                    .buttonStyle(.plain)
                    .disabled(isBusy)
                    .padding(.horizontal)
                    .padding(.bottom, 24)
                }
                .padding(.top, 12)
            }
            .background(Theme.backgroundGradient.ignoresSafeArea())
            .navigationTitle("Character Studio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Adopt") {
                        saveAndAdoptCharacter()
                    }
                    .fontWeight(.semibold)
                    .disabled(isBusy)
                }
            }
            .onDisappear { creationTask?.cancel() }
        }
    }

    // MARK: - AI Header Banner
    private var aiHeaderBanner: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.pink, Color.purple, Color.blue, Theme.mint],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 46, height: 46)

                Image(systemName: "sparkles")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text("Apple Intelligence")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                    Text("AI")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.purple.opacity(0.18))
                        .foregroundStyle(Color.purple)
                        .clipShape(Capsule())
                }

                Text("Describe a companion and Apple Intelligence designs it, then draws it very happy, normal and sad so it can react to your habits.")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [Color.purple.opacity(0.4), Theme.mint.opacity(0.3), Color.blue.opacity(0.3)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.5
                        )
                )
        )
        .padding(.horizontal)
    }

    // MARK: - Prompt Input Section
    private var promptInputSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Character Prompt")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(.primary)

            ZStack(alignment: .topLeading) {
                if promptText.isEmpty {
                    Text("Describe your companion... (e.g. A celestial fire dragon who loves sunrise workouts and gives fiery encouragement)")
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                }

                TextEditor(text: $promptText)
                    .font(.system(.body, design: .rounded))
                    .frame(minHeight: 80)
                    .scrollContentBackground(.hidden)
                    .padding(8)
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(uiColor: .tertiarySystemGroupedBackground))
            )

            // Prompt Suggestion Chips
            VStack(alignment: .leading, spacing: 6) {
                Text("Inspiration Ideas")
                    .font(.system(.caption2, design: .rounded, weight: .semibold))
                    .foregroundStyle(.secondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(CharacterGenerationService.suggestedPrompts, id: \.self) { idea in
                            Button {
                                promptText = idea
                            } label: {
                                Text(idea)
                                    .font(.system(.caption, design: .rounded, weight: .medium))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        Capsule()
                                            .fill(Color(uiColor: .secondarySystemGroupedBackground))
                                            .overlay(Capsule().stroke(Color.primary.opacity(0.08), lineWidth: 1))
                                    )
                                    .foregroundStyle(.primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            // Design the character, then draw all three mood poses
            Button {
                createCompanion()
            } label: {
                HStack(spacing: 8) {
                    if isBusy {
                        ProgressView()
                            .tint(.white)
                        Text(progressLabel)
                            .fontWeight(.semibold)
                    } else {
                        Image(systemName: "wand.and.stars")
                        Text(artwork == nil ? "Create Companion with Apple Intelligence" : "Re-create Companion")
                            .fontWeight(.semibold)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    LinearGradient(
                        colors: [Color.purple, Color.indigo, Theme.mint],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: Color.purple.opacity(0.35), radius: 6, y: 3)
            }
            .disabled(isBusy)
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
        .padding(.horizontal)
    }

    private var progressLabel: String {
        switch artist.step {
        case .drawing(let mood, let attempt):
            let number = (CharacterArtworkService.drawingOrder.firstIndex(of: mood) ?? 0) + 1
            let pose = "\(mood.poseName.lowercased()) pose (\(number)/\(CharacterArtworkService.drawingOrder.count))"
            return attempt == 1 ? "Drawing \(pose)..." : "Redrawing \(pose), try \(attempt)..."
        case .checking(let mood):
            return "Checking the \(mood.poseName.lowercased()) pose..."
        case .bringingToLife:
            return "Bringing it to life..."
        case .idle:
            return "Designing your companion..."
        }
    }

    // MARK: - Artwork Preview Section
    private var artworkPreviewSection: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Companion Artwork")
                        .font(.system(.headline, design: .rounded))
                    Text(generatedCharacter.speciesTitle)
                        .font(.system(.caption, design: .rounded, weight: .semibold))
                        .foregroundStyle(generatedCharacter.colorScheme.swatch)
                }
                Spacer()
            }

            // Central animated hero card
            ZStack {
                // Background Ambient Aura
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(generatedCharacter.colorScheme.gradient(for: previewMood))
                    .opacity(0.2)
                    .blur(radius: 20)

                VStack(spacing: 14) {
                    previewStage
                        .frame(height: 190)

                    VStack(spacing: 4) {
                        Text(generatedCharacter.name.isEmpty ? "Nova" : generatedCharacter.name)
                            .font(.system(.title2, design: .rounded, weight: .bold))
                            .foregroundStyle(.primary)

                        Text("“\(generatedCharacter.motto)”")
                            .font(.system(.footnote, design: .rounded).italic())
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                    }
                }
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(Color(uiColor: .tertiarySystemGroupedBackground).opacity(0.9))
                )
            }

            poseStrip

            if let artworkError {
                Text(artworkError)
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }

            if artwork != nil {
                HStack(spacing: 10) {
                    Button {
                        redrawArtwork()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "paintbrush.pointed.fill")
                                .foregroundStyle(Color.pink)
                            Text("Redraw Artwork")
                                .font(.system(.subheadline, design: .rounded, weight: .medium))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.pink.opacity(0.12))
                        )
                        .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                    .disabled(isBusy || !supportsImagePlayground)

                    Button {
                        withAnimation {
                            artwork = nil
                            artworkChanged = true
                        }
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(.red)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color.red.opacity(0.12))
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(isBusy)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
        .padding(.horizontal)
    }

    @ViewBuilder
    private var previewStage: some View {
        if let image = poseImage(for: previewMood) ?? poseImage(for: .content) {
            LivingCompanionImage(
                image: image,
                mood: previewMood,
                isCutout: !artist.isWorking && artwork?.isCutout == true,
                size: CGSize(width: 180, height: 170)
            )
            .modifier(CompanionReactions(mood: previewMood, activityCount: 0, size: 80))
        } else if artist.isWorking {
            VStack(spacing: 12) {
                ProgressView()
                Text(progressLabel)
                    .font(.system(.subheadline, design: .rounded, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        } else {
            Button {
                redrawArtwork()
            } label: {
                VStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color.pink.opacity(0.3), Color.purple.opacity(0.3), Theme.mint.opacity(0.3)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 70, height: 70)

                        Image(systemName: generatedCharacter.iconSymbol.isEmpty ? "paintpalette.fill" : generatedCharacter.iconSymbol)
                            .font(.system(size: 28))
                            .foregroundStyle(generatedCharacter.colorScheme.swatch)
                    }

                    Text(supportsImagePlayground ? "Draw Your Companion" : "Artwork Unavailable")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(.primary)

                    Text(supportsImagePlayground ? "Creates very happy, normal and sad poses" : "Image Playground isn't available on this device")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(width: 220, height: 170)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(
                            style: StrokeStyle(lineWidth: 2, dash: [6, 4])
                        )
                        .foregroundStyle(Color.purple.opacity(0.4))
                )
            }
            .buttonStyle(.plain)
            .disabled(!supportsImagePlayground || isBusy)
        }
    }

    /// One tile per mood; tapping a tile previews that mood.
    private var poseStrip: some View {
        HStack(spacing: 10) {
            ForEach([CompanionMood.energetic, .content, .lazy], id: \.self) { mood in
                Button {
                    previewMood = mood
                } label: {
                    VStack(spacing: 6) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color(uiColor: .tertiarySystemGroupedBackground))

                            if let image = poseImage(for: mood) {
                                let isCutout = !artist.isWorking && artwork?.isCutout == true
                                Image(uiImage: image)
                                    .resizable()
                                    .aspectRatio(contentMode: isCutout ? .fit : .fill)
                                    .padding(isCutout ? 6 : 0)
                            } else if artist.step.mood == mood {
                                ProgressView()
                            } else {
                                Text(mood.poseEmoji)
                                    .font(.title2)
                                    .opacity(0.4)
                            }
                        }
                        .frame(height: 76)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color.purple.opacity(previewMood == mood ? 0.7 : 0), lineWidth: 2)
                        )

                        Text(mood.poseName)
                            .font(.system(.caption, design: .rounded, weight: previewMood == mood ? .semibold : .regular))
                            .foregroundStyle(previewMood == mood ? .primary : .secondary)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// The pose to show for a mood: the live draft while drawing, otherwise the finished artwork.
    private func poseImage(for mood: CompanionMood) -> UIImage? {
        artist.isWorking ? draftPoses[mood] : artwork?.pose(for: mood)
    }

    // MARK: - Customization Section
    private var customizationSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Customize Details")
                .font(.system(.headline, design: .rounded))

            // Name Field
            VStack(alignment: .leading, spacing: 6) {
                Text("Companion Name")
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(.secondary)
                TextField("Name", text: $generatedCharacter.name)
                    .textFieldStyle(.roundedBorder)
            }

            // Species Archetype Field
            VStack(alignment: .leading, spacing: 6) {
                Text("Species Archetype")
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(.secondary)
                TextField("Species Title", text: $generatedCharacter.speciesTitle)
                    .textFieldStyle(.roundedBorder)
            }

            // Appearance Field (drives the artwork)
            VStack(alignment: .leading, spacing: 6) {
                Text("Look")
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(.secondary)
                TextField("Body shape, colors, signature features", text: $generatedCharacter.appearance, axis: .vertical)
                    .lineLimit(2...4)
                    .textFieldStyle(.roundedBorder)
                Text("Used to draw every mood. Tap Redraw Artwork after changing it.")
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(.tertiary)
            }

            // Habit Motto Field
            VStack(alignment: .leading, spacing: 6) {
                Text("Habit Motto / Quote")
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(.secondary)
                TextField("Motto", text: $generatedCharacter.motto)
                    .textFieldStyle(.roundedBorder)
            }

            // Color Scheme Aura Selection
            VStack(alignment: .leading, spacing: 8) {
                Text("Aura Palette")
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(.secondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(CompanionColorScheme.allCases) { scheme in
                            Button {
                                generatedCharacter.colorScheme = scheme
                            } label: {
                                VStack(spacing: 4) {
                                    Circle()
                                        .fill(scheme.swatch)
                                        .frame(width: 36, height: 36)
                                        .overlay(
                                            Circle()
                                                .stroke(Color.primary, lineWidth: generatedCharacter.colorScheme == scheme ? 2.5 : 0)
                                                .padding(-3)
                                        )

                                    Text(scheme.displayName)
                                        .font(.system(.caption2, design: .rounded))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
        .padding(.horizontal)
    }

    // MARK: - Actions
    private func createCompanion() {
        creationTask?.cancel()
        creationTask = Task {
            let character = await generator.generateCharacter(from: promptText)
            guard !Task.isCancelled else { return }
            withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                generatedCharacter = character
            }
            await drawArtwork()
        }
    }

    private func redrawArtwork() {
        creationTask?.cancel()
        creationTask = Task { await drawArtwork() }
    }

    private func drawArtwork() async {
        guard supportsImagePlayground else {
            artworkError = "Image Playground isn't available on this device, so your companion will use its icon."
            return
        }
        artworkError = nil
        draftPoses = [:]
        do {
            let result = try await artist.drawArtwork(for: generatedCharacter) { mood, image in
                withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                    draftPoses[mood] = image
                    previewMood = mood
                }
            }
            withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                artwork = result
                artworkChanged = true
                previewMood = .energetic
            }
            if !result.unconfirmedMoods.isEmpty {
                let names = CharacterArtworkService.drawingOrder
                    .filter(result.unconfirmedMoods.contains)
                    .map { $0.poseName.lowercased() }
                    .joined(separator: " and ")
                artworkError = "The \(names) pose didn't come out clearly after \(CharacterArtworkService.maxAttempts) tries, so the closest one is used. Tap Redraw Artwork to try again."
            }
            if !result.missingMoods.isEmpty {
                let names = CharacterArtworkService.drawingOrder
                    .filter(result.missingMoods.contains)
                    .map { $0.poseName.lowercased() }
                    .joined(separator: " and ")
                artworkError = "Image Playground couldn't draw the \(names) pose, so it uses the normal pose. Tap Redraw Artwork to try again."
            }
        } catch {
            artworkError = CharacterArtworkService.message(for: error)
        }
        draftPoses = [:]
    }

    private func saveAndAdoptCharacter() {
        let manager = CustomCharacterManager.shared
        manager.save(character: generatedCharacter)
        if artworkChanged {
            if let artwork {
                manager.saveArtwork(artwork)
            } else {
                manager.deleteArtwork()
            }
        }

        // Set as active companion
        speciesRaw = CompanionSpecies.custom.rawValue
        activeCompanionName = generatedCharacter.name
        activeColorSchemeRaw = generatedCharacter.colorScheme.rawValue

        WidgetRefresher.reloadAll()
        let haptic = UINotificationFeedbackGenerator()
        haptic.notificationOccurred(.success)
        dismiss()
    }
}

private extension CompanionMood {
    var poseName: String {
        switch self {
        case .energetic: return "Very Happy"
        case .content: return "Normal"
        case .lazy: return "Sad"
        }
    }

    var poseEmoji: String {
        switch self {
        case .energetic: return "⚡️"
        case .content: return "🌿"
        case .lazy: return "💤"
        }
    }
}
