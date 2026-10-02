import SwiftUI
import UIKit
#if canImport(ImagePlayground)
import ImagePlayground
#endif

struct CharacterCreationView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("companionSpecies", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var speciesRaw: String = CompanionSpecies.cat.rawValue
    @AppStorage("companionName", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var activeCompanionName: String = ""
    @AppStorage("companionColorScheme", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var activeColorSchemeRaw: String = CompanionColorScheme.classic.rawValue

    @StateObject private var generator = CharacterGenerationService.shared

    @State private var promptText: String = ""
    @State private var generatedCharacter: CustomCharacterData = CustomCharacterManager.shared.loadCustomCharacter()
    @State private var customAvatarImage: UIImage? = CustomCharacterManager.shared.loadCustomImage()
    @State private var previewMood: CompanionMood = .energetic
    @State private var showingImagePlayground: Bool = false
    @State private var isBreathing: Bool = false

    private var effectiveConcept: String {
        let trimmed = promptText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return trimmed
        }
        return "\(generatedCharacter.speciesTitle), cute 3D character companion"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Apple Intelligence Header Banner
                    aiHeaderBanner

                    // Prompt Input Card
                    promptInputSection

                    // Full Image Hero Preview Card
                    fullImagePreviewSection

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
                    }
                    .buttonStyle(.plain)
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
                }
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                    isBreathing = true
                }
            }
            #if canImport(ImagePlayground)
            .modifier(ImagePlaygroundModifier(
                isPresented: $showingImagePlayground,
                concept: effectiveConcept,
                onCompletion: { url in
                    if let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                            self.customAvatarImage = image
                        }
                    }
                }
            ))
            #endif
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

                Text("Enter any prompt to generate a full 3D character with Image Playground, inspiring motto, and colors.")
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

            // Generate Character & Launch Image Playground Button
            Button {
                Task {
                    await generateCharacterAndOpenPlayground()
                }
            } label: {
                HStack(spacing: 8) {
                    if generator.isGenerating {
                        ProgressView()
                            .tint(.white)
                        Text("Creating with Apple Intelligence...")
                            .fontWeight(.semibold)
                    } else {
                        Image(systemName: "wand.and.stars")
                        Text(customAvatarImage == nil ? "Generate Character with Apple Intelligence" : "Re-generate Character & Artwork")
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
            .disabled(generator.isGenerating)
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
        .padding(.horizontal)
    }

    // MARK: - Full Image Hero Preview Section
    private var fullImagePreviewSection: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Generated Character Image")
                        .font(.system(.headline, design: .rounded))
                    Text(generatedCharacter.speciesTitle)
                        .font(.system(.caption, design: .rounded, weight: .semibold))
                        .foregroundStyle(generatedCharacter.colorScheme.swatch)
                }
                Spacer()

                // Mood Switcher for Preview
                Picker("Preview Mood", selection: $previewMood) {
                    Text("⚡️ Active").tag(CompanionMood.energetic)
                    Text("🌿 Content").tag(CompanionMood.content)
                    Text("💤 Lazy").tag(CompanionMood.lazy)
                }
                .pickerStyle(.segmented)
                .frame(width: 170)
            }

            // Central Hero Artwork Card
            ZStack {
                // Background Ambient Aura
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(generatedCharacter.colorScheme.gradient(for: previewMood))
                    .opacity(0.2)
                    .blur(radius: 20)

                VStack(spacing: 14) {
                    if let image = customAvatarImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 160, height: 160)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .stroke(
                                        generatedCharacter.colorScheme.gradient(for: previewMood),
                                        lineWidth: 3.5
                                    )
                            )
                            .shadow(color: .black.opacity(0.3), radius: 12, y: 6)
                            .scaleEffect(isBreathing ? 1.03 : 0.98)
                    } else {
                        Button {
                            showingImagePlayground = true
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

                                    Image(systemName: "paintpalette.fill")
                                        .font(.system(size: 28))
                                        .foregroundStyle(Color.pink)
                                }

                                Text("Create 3D Artwork in Image Playground")
                                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                    .foregroundStyle(.primary)

                                Text("Tap to generate full character art")
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundStyle(.secondary)
                            }
                            .frame(width: 180, height: 160)
                            .background(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .strokeBorder(
                                        style: StrokeStyle(lineWidth: 2, dash: [6, 4])
                                    )
                                    .foregroundStyle(Color.purple.opacity(0.4))
                            )
                        }
                        .buttonStyle(.plain)
                    }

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

            // Image Playground Action Buttons
            HStack(spacing: 10) {
                Button {
                    showingImagePlayground = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "paintpalette.fill")
                            .foregroundStyle(Color.pink)
                        Text(customAvatarImage == nil ? "Open Image Playground" : "Edit in Image Playground")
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

                if customAvatarImage != nil {
                    Button {
                        withAnimation {
                            customAvatarImage = nil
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
    private func generateCharacterAndOpenPlayground() async {
        let character = await generator.generateCharacter(from: promptText)
        withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
            self.generatedCharacter = character
        }
        // Immediately present Image Playground for full character image creation
        showingImagePlayground = true
    }

    private func saveAndAdoptCharacter() {
        // Save custom character data and avatar image
        CustomCharacterManager.shared.save(
            character: generatedCharacter,
            newImage: customAvatarImage
        )
        if customAvatarImage == nil {
            CustomCharacterManager.shared.deleteCustomImage()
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

// MARK: - Image Playground Sheet Helper
#if canImport(ImagePlayground)
struct ImagePlaygroundModifier: ViewModifier {
    @Binding var isPresented: Bool
    let concept: String
    let onCompletion: (URL) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.1, macOS 15.2, visionOS 2.1, *) {
            content.imagePlaygroundSheet(
                isPresented: $isPresented,
                concept: concept,
                onCompletion: onCompletion
            )
        } else {
            content
        }
    }
}
#endif
