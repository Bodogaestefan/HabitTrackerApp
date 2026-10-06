import SwiftUI
import UIKit
import ImagePlayground
import PhotosUI
import PencilKit

/// Edits the current companion, or (with Pro) designs a new one for the collection: Apple Intelligence
/// designs it from a description, then Image Playground draws it very happy, normal and sad.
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
    @State private var showingPaywall = false
    /// Set once a new companion is designed here; saving then adds it to the collection instead of
    /// changing the current one.
    @State private var isNewDesign = false
    /// A photo or sketch to design the companion from.
    @State private var startingPoint: CompanionReference?
    @State private var photoItem: PhotosPickerItem?
    @State private var showingSketchPad = false
    @StateObject private var store = StoreService.shared

    /// Whether the companion on screen is Sprout. It stops being Sprout once a new companion is designed.
    @State private var isSprout: Bool
    private let startsNew: Bool

    /// `designNew` opens straight to designing a new companion instead of editing the current one.
    init(designNew: Bool = false) {
        let manager = CustomCharacterManager.shared
        let saved = designNew ? nil : manager.loadCharacter()
        _character = State(initialValue: saved)
        _artwork = State(initialValue: saved == nil ? nil : manager.loadArtwork())
        _isSprout = State(initialValue: !designNew && CompanionStore.isDefault)
        startsNew = designNew || saved == nil
    }

    /// The mood being created in Image Playground's own sheet; nil when the sheet isn't being used.
    @State private var playgroundMood: CompanionMood?
    @State private var playgroundPoses: [CompanionMood: UIImage] = [:]
    @State private var showingPlayground = false
    @State private var assembling = false

    /// Whether poses are being drawn right now, in the background or in Image Playground's sheet.
    private var isDrawing: Bool { artist.isWorking || playgroundMood != nil || assembling }
    private var isBusy: Bool { designer.isGenerating || isDrawing }

    private var canSave: Bool {
        guard let character, !isBusy else { return false }
        // A newly designed companion needs its artwork before it can replace the current one.
        return !character.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (isSprout || artwork != nil)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    hero
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)

                if supportsImagePlayground {
                    describeSection
                }

                if character != nil {
                    detailsSection
                }

            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(startsNew ? "New Companion" : "Your Companion")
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
            .tint(Theme.accent)
            .sheet(isPresented: $showingPaywall) { PaywallView() }
            .sheet(isPresented: $showingSketchPad) {
                SketchPadView { startingPoint = .sketch($0) }
            }
            .onChange(of: photoItem) { _, item in
                Task { await loadPhoto(item) }
            }
            // On iOS 27, and for ChatGPT on any version, images can only be created in Image Playground's own sheet.
            .imagePlaygroundSheet(
                isPresented: $showingPlayground,
                concepts: playgroundConcepts,
                sourceImage: playgroundSourceImage,
                onCompletion: playgroundCreated,
                onCancellation: playgroundCancelled
            )
            .imagePlaygroundGenerationStyle(Self.playgroundStyle, in: [.animation, .illustration, .externalProvider])
            .modifier(PlaygroundOptions(editingReference: playgroundMood != nil && playgroundMood != .content))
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
                    .foregroundStyle(Theme.caution)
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
                size: CGSize(width: 180, height: 170),
                blinkImage: isSprout && !artworkChanged ? CompanionStore.blinkImage(for: previewMood) : nil
            )
            .modifier(CompanionReactions(mood: previewMood, activityCount: 0, size: 76))
        } else if !isBusy {
            VStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(Theme.accent)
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
        if let mood = playgroundMood {
            let number = (CharacterArtworkService.drawingOrder.firstIndex(of: mood) ?? 0) + 1
            return "Create the \(mood.title.lowercased()) pose in Image Playground (\(number)/\(CharacterArtworkService.drawingOrder.count))"
        }
        if assembling {
            return "Bringing it to life"
        }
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
        isDrawing ? draftPoses[mood] : artwork?.pose(for: mood)
    }

    // MARK: - Describe

    private var describeSection: some View {
        Section {
            TextField(startingPoint == nil ? "A tiny cloud dragon who loves sunrise runs" : "Anything to add? (optional)",
                      text: $promptText, axis: .vertical)
                .lineLimit(3...6)

            if let startingPoint {
                HStack(spacing: 12) {
                    Image(uiImage: startingPoint.image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 52, height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(startingPoint.kind == "photo" ? "Starting from your photo" : "Starting from your sketch")
                            .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        Text("Your companion will be based on it.")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        withAnimation { self.startingPoint = nil; photoItem = nil }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove")
                }
            } else {
                HStack(spacing: 10) {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label("From a Photo", systemImage: "photo")
                            .frame(maxWidth: .infinity)
                    }
                    Button {
                        showingSketchPad = true
                    } label: {
                        Label("Sketch It", systemImage: "pencil.and.scribble")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.bordered)
                .disabled(isBusy)
            }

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
                Label("Design My Companion", systemImage: needsProForChanges ? "crown.fill" : "wand.and.stars")
            }
            .buttonStyle(.primary)
            .disabled(isBusy || (promptIsEmpty && startingPoint == nil))
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 12, trailing: 16))
        } header: {
            Text("Design your own companion")
        } footer: {
            if startingPoint != nil && !IntelligenceModel.isAvailable(for: .vision) {
                Text("This iPhone can't read photos and sketches yet, so yours will guide the drawing. Add a short description so Apple Intelligence knows what the character is.")
            } else {
                Text(store.isPro
                 ? "Describe any character, or start from a photo or sketch. Apple Intelligence designs it, then draws it very happy, normal and sad so it can react to your habits."
                 : "With Pro, describe any character, or start from a photo or sketch, and Apple Intelligence designs it, then draws it very happy, normal and sad.")
            }
        }
    }

    private var promptIsEmpty: Bool {
        promptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: - Details

    @ViewBuilder
    private var detailsSection: some View {
        if isSprout {
            Section {
                LabeledContent("Name") {
                    TextField("Name", text: detail(\.name))
                        .multilineTextAlignment(.trailing)
                }
            } header: {
                Text("Details")
            } footer: {
                Text(supportsImagePlayground
                     ? "Sprout comes with \(AppInfo.name). Give it any name you like, or design your own companion above."
                     : "Sprout comes with \(AppInfo.name). Give it any name you like. Designing your own companion needs an iPhone with Apple Intelligence.")
            }
        } else {
            designedDetailsSection
        }
    }

    private var designedDetailsSection: some View {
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

    /// Sprout is free; designing and redrawing your own companion is part of Pro.
    private var needsProForChanges: Bool {
        !store.isPro
    }

    private func createCompanion() {
        guard !needsProForChanges else {
            showingPaywall = true
            return
        }
        creationTask?.cancel()
        creationTask = Task {
            let designed = await designer.generateCharacter(from: promptText, reference: startingPoint)
            guard !Task.isCancelled else { return }
            notice = designer.fallbackNote
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) {
                character = designed
                isSprout = false
                isNewDesign = true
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
        if Self.drawsInPlaygroundSheet {
            startPlayground()
            return
        }
        notice = designer.fallbackNote
        draftPoses = [:]
        do {
            let result = try await artist.drawArtwork(for: character, startingFrom: startingPoint) { mood, image in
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
            notice = Self.notice(for: result) ?? result.styleNote ?? designer.fallbackNote
        } catch where CharacterArtworkService.isUnsupported(error) {
            // Background drawing isn't available here; create the poses in Image Playground's sheet instead.
            draftPoses = [:]
            startPlayground()
            return
        } catch {
            notice = CharacterArtworkService.message(for: error)
        }
        draftPoses = [:]
    }

    // MARK: - Image Playground sheet

    /// iOS 27 moved Image Playground to Private Cloud Compute and dropped background drawing (ImageCreator),
    /// and ChatGPT was never available there, so in those cases each pose is created in Image Playground's sheet.
    private static var drawsInPlaygroundSheet: Bool {
        if AppSettings.shared.imageStyle == .chatGPT { return true }
        if #available(iOS 27.0, *) { return true }
        return false
    }

    /// The style the sheet opens with, from Settings.
    private static var playgroundStyle: ImagePlaygroundStyle {
        switch AppSettings.shared.imageStyle {
        case .animation: return .animation
        case .illustration: return .illustration
        case .chatGPT: return .externalProvider
        }
    }

    /// Opens Image Playground once per mood: the normal pose from the description, then the other moods
    /// redrawn from it so they show the same character.
    private func startPlayground() {
        notice = designer.fallbackNote
        draftPoses = [:]
        playgroundPoses = [:]
        playgroundMood = .content
        showingPlayground = true
    }

    private var playgroundConcepts: [ImagePlaygroundConcept] {
        guard let character, let mood = playgroundMood else { return [] }
        if mood == .content {
            // A photo goes in as the sheet's source image; a sketch as a drawing concept.
            let sketch: [ImagePlaygroundConcept] = if case .sketch = startingPoint { CompanionArtPrompt.startingConcepts(startingPoint) } else { [] }
            return sketch + CompanionArtPrompt.concepts(for: character, mood: mood)
        }
        return CompanionArtPrompt.editInstructions(for: mood).map { .text($0) }
            + [.text("keep the same \(CompanionArtPrompt.subjectName(for: character)), colors and markings")]
    }

    /// The normal pose starts from the user's photo; the other moods start from the normal pose.
    private var playgroundSourceImage: Image? {
        if playgroundMood == .content {
            if case .photo(let photo) = startingPoint { return Image(uiImage: photo) }
            return nil
        }
        return playgroundPoses[.content].map { Image(uiImage: $0) }
    }

    private func loadPhoto(_ item: PhotosPickerItem?) async {
        guard let item, let data = try? await item.loadTransferable(type: Data.self), let photo = UIImage(data: data) else { return }
        // Large photos only slow the models down; 1024 points on the long side is plenty.
        let scale = min(1, 1024 / max(photo.size.width, photo.size.height))
        let size = CGSize(width: photo.size.width * scale, height: photo.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).image { _ in photo.draw(in: CGRect(origin: .zero, size: size)) }
        withAnimation { startingPoint = .photo(resized) }
    }

    private func playgroundCreated(_ url: URL) {
        guard let mood = playgroundMood, let data = try? Data(contentsOf: url), let image = UIImage(data: data) else {
            playgroundCancelled()
            return
        }
        playgroundPoses[mood] = image
        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) {
            draftPoses[mood] = image
            previewMood = mood
        }
        let order = CharacterArtworkService.drawingOrder
        guard let index = order.firstIndex(of: mood), index + 1 < order.count else {
            finishPlayground()
            return
        }
        playgroundMood = order[index + 1]
        Task {
            // Let the previous sheet finish closing before opening the next one.
            try? await Task.sleep(for: .milliseconds(700))
            showingPlayground = true
        }
    }

    private func playgroundCancelled() {
        guard playgroundPoses[.content] != nil else {
            playgroundMood = nil
            draftPoses = [:]
            return
        }
        // Keep what was made; the normal pose stands in for the rest.
        finishPlayground()
    }

    private func finishPlayground() {
        playgroundMood = nil
        assembling = true
        let drawn = playgroundPoses.compactMapValues(\.cgImage)
        Task {
            var result = await CharacterArtworkService.assemble(drawn)
            result.missingMoods = Set(CompanionMood.allCases).subtracting(drawn.keys)
            var cutOff: [CompanionMood] = []
            for mood in CharacterArtworkService.drawingOrder {
                if let image = drawn[mood], await CompanionCutout.isCutOffConcurrently(image) {
                    cutOff.append(mood)
                }
            }
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) {
                artwork = result
                artworkChanged = true
                previewMood = .energetic
            }
            if !cutOff.isEmpty {
                let names = cutOff.map { $0.title.lowercased() }.joined(separator: " and ")
                notice = "The \(names) pose reaches the edge of the picture, so part of the character may be cut off. Try Redraw Artwork for a drawing that fits."
            } else {
                notice = Self.notice(for: result) ?? designer.fallbackNote
            }
            assembling = false
            draftPoses = [:]
        }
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
        let collection = CompanionCollection.shared
        if isNewDesign, let artwork {
            // A new design joins the collection and becomes the current companion; the old one stays collected.
            collection.add(character, artwork: artwork)
        } else {
            collection.updateCurrent(character, artwork: artworkChanged ? artwork : nil)
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss()
    }
}

/// Image Playground options for the companion sheet: no personalization from the user's photos, and on iOS 27
/// mood poses edit the normal pose instead of drawing a new character.
private struct PlaygroundOptions: ViewModifier {
    let editingReference: Bool

    func body(content: Content) -> some View {
        if #available(iOS 27.0, *) {
            var options = ImagePlaygroundOptions()
            options.personalization = .disabled
            options.creationStrategy = editingReference ? .editExisting : .generateNew
            // A taller canvas leaves room above and below a standing character, so ears and feet fit.
            options.sizeSpecification = .closest(to: CGSize(width: 1024, height: 1280))
            return AnyView(content.imagePlaygroundOptions(options))
        } else if #available(iOS 26.4, *) {
            var options = ImagePlaygroundOptions()
            options.personalization = .disabled
            return AnyView(content.imagePlaygroundOptions(options))
        } else {
            return AnyView(content)
        }
    }
}
