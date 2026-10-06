import SwiftUI
import SwiftData
import ImagePlayground

/// Every companion the user has collected, as numbered cards. Tap one to see it in every mood,
/// check your time together, or make it your companion.
struct CompanionCollectionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.supportsImagePlayground) private var supportsImagePlayground
    @StateObject private var collection = CompanionCollection.shared
    @StateObject private var store = StoreService.shared

    @State private var showingStudio = false
    @State private var showingPaywall = false

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(collection.companions.count == 1 ? "1 companion collected" : "\(collection.companions.count) companions collected")
                        .font(.system(.subheadline, design: .rounded, weight: .medium))
                        .foregroundStyle(.secondary)

                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(collection.companions) { companion in
                            NavigationLink(value: companion.id) {
                                CompanionCard(
                                    companion: companion,
                                    image: collection.thumbnail(of: companion.id),
                                    isCurrent: companion.id == collection.activeID
                                )
                            }
                            .buttonStyle(.plain)
                        }
                        DesignNewCard(isLocked: !store.isPro, isAvailable: supportsImagePlayground, action: designNew)
                    }
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Companions")
            .navigationDestination(for: UUID.self) { id in
                CompanionDetailView(id: id)
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .tint(Theme.accent)
            .sheet(isPresented: $showingStudio) { CompanionStudioView(designNew: true) }
            .sheet(isPresented: $showingPaywall) { PaywallView() }
        }
    }

    private func designNew() {
        guard supportsImagePlayground else { return }
        if store.isPro {
            showingStudio = true
        } else {
            showingPaywall = true
        }
    }
}

// MARK: - Cards

private struct CompanionCard: View {
    let companion: CollectedCompanion
    let image: UIImage?
    let isCurrent: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .top) {
                LinearGradient(colors: [companion.tintColor.opacity(0.65), companion.tintColor.opacity(0.22)],
                               startPoint: .top, endPoint: .bottom)
                // A soft halo behind the character, like a card's spotlight.
                Circle()
                    .fill(.white.opacity(0.35))
                    .frame(width: 120, height: 120)
                    .blur(radius: 18)
                    .offset(y: 30)

                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: companion.isCutout ? .fit : .fill)
                        .frame(height: 118)
                        .clipShape(RoundedRectangle(cornerRadius: companion.isCutout ? 0 : 16, style: .continuous))
                        .shadow(color: .black.opacity(0.15), radius: 4, y: 3)
                        .padding(.top, 30)
                }

                HStack {
                    Text(companion.numberLabel)
                        .font(.system(.caption2, design: .monospaced, weight: .bold))
                        .foregroundStyle(.black.opacity(0.55))
                    Spacer()
                    if isCurrent {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(Theme.accent, in: Circle())
                            .accessibilityLabel("Current companion")
                    }
                }
                .frame(height: 22)
                .padding(10)
            }
            .frame(height: 158)
            .clipped()

            VStack(alignment: .leading, spacing: 5) {
                Text(companion.name)
                    .font(.system(.headline, design: .rounded))
                    .lineLimit(1)
                SpeciesBadge(text: companion.speciesTitle, tint: companion.tintColor, font: .system(.caption2, design: .rounded, weight: .semibold))
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(isCurrent ? Theme.accent : .clear, lineWidth: 2.5)
        )
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(companion.numberLabel), \(companion.name), \(companion.speciesTitle)\(isCurrent ? ", current companion" : "")")
    }
}

private struct DesignNewCard: View {
    let isLocked: Bool
    let isAvailable: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                Image(systemName: isAvailable ? "plus" : "wand.and.stars")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(isAvailable ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Color.secondary.opacity(0.4)), in: Circle())
                Text("Design New")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(isAvailable ? .primary : .secondary)
                if !isAvailable {
                    Text("Needs Apple Intelligence")
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(.secondary)
                } else if isLocked {
                    Label("Pro", systemImage: "crown.fill")
                        .font(.system(.caption, design: .rounded, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                } else {
                    Text("Describe any character")
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 230)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
                    .foregroundStyle(Theme.accent.opacity(isAvailable ? 0.5 : 0.2))
            )
        }
        .buttonStyle(.plain)
        .disabled(!isAvailable)
    }
}

// MARK: - Detail

/// One companion up close: every mood, your time together, and the actions for it.
struct CompanionDetailView: View {
    let id: UUID

    @Environment(\.dismiss) private var dismiss
    @StateObject private var collection = CompanionCollection.shared
    @Query private var habits: [Habit]

    @State private var mood: CompanionMood = .content
    @State private var renaming = false
    @State private var newName = ""
    @State private var confirmingRemoval = false
    @State private var showingStudio = false

    var body: some View {
        if let companion = collection.companion(id) {
            content(companion)
        } else {
            ContentUnavailableView("Companion Removed", systemImage: "sparkles")
        }
    }

    private func content(_ companion: CollectedCompanion) -> some View {
        let isCurrent = companion.id == collection.activeID
        let days = collection.daysTogether(companion).count
        let completed = collection.habitsCompleted(with: companion, habits: habits)

        return ScrollView {
            VStack(spacing: 18) {
                ZStack(alignment: .topLeading) {
                    MoodSceneView(mood: mood)
                    if let pose = collection.pose(of: companion.id, mood: mood) {
                        LivingCompanionImage(
                            image: pose,
                            mood: mood,
                            isCutout: companion.isCutout,
                            size: CGSize(width: 200, height: 186),
                            blinkImage: collection.blink(of: companion.id, mood: mood)
                        )
                        .modifier(CompanionReactions(mood: mood, activityCount: 0, size: 82))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 14)
                    }
                    Text(companion.numberLabel)
                        .font(.system(.caption, design: .monospaced, weight: .bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(12)
                }
                .frame(height: 300)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

                Picker("Mood", selection: $mood) {
                    ForEach([CompanionMood.energetic, .content, .lazy], id: \.self) { mood in
                        Text(mood.title).tag(mood)
                    }
                }
                .pickerStyle(.segmented)

                VStack(spacing: 6) {
                    Text(companion.name)
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    SpeciesBadge(text: companion.speciesTitle, tint: companion.tintColor, font: .system(.subheadline, design: .rounded, weight: .semibold))
                    if !companion.motto.isEmpty {
                        Text("“\(companion.motto)”")
                            .font(.system(.footnote, design: .rounded).italic())
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.top, 2)
                    }
                }

                HStack(spacing: 10) {
                    StatTile(value: "\(days)", label: days == 1 ? "day together" : "days together", icon: "calendar")
                    StatTile(value: "\(completed)", label: "habits done together", icon: "checkmark.circle.fill")
                    StatTile(value: companion.collectedAt.formatted(.dateTime.day().month(.abbreviated)), label: "joined", icon: "sparkles")
                }

                VStack(spacing: 10) {
                    if isCurrent {
                        Label("\(companion.name) is your companion", systemImage: "checkmark.seal.fill")
                            .font(.system(.subheadline, design: .rounded, weight: .semibold))
                            .foregroundStyle(Theme.accentText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Theme.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    } else {
                        Button {
                            collection.choose(companion.id)
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                        } label: {
                            Text("Make \(companion.name) My Companion")
                        }
                        .buttonStyle(.primary)
                    }

                    HStack(spacing: 10) {
                        Button {
                            newName = companion.name
                            renaming = true
                        } label: {
                            Label("Rename", systemImage: "pencil")
                                .frame(maxWidth: .infinity)
                        }
                        if isCurrent && !companion.isSprout {
                            Button {
                                showingStudio = true
                            } label: {
                                Label("Edit", systemImage: "slider.horizontal.3")
                                    .frame(maxWidth: .infinity)
                            }
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)

                    if !companion.isSprout {
                        Button("Remove from Collection", role: .destructive) {
                            confirmingRemoval = true
                        }
                        .font(.system(.subheadline, design: .rounded))
                        .padding(.top, 4)
                    }
                }
            }
            .padding()
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(companion.name)
        .navigationBarTitleDisplayMode(.inline)
        .alert("Rename \(companion.name)", isPresented: $renaming) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Save") { collection.rename(companion.id, to: newName) }
        }
        .confirmationDialog("Remove \(companion.name)?", isPresented: $confirmingRemoval, titleVisibility: .visible) {
            Button("Remove \(companion.name)", role: .destructive) {
                collection.remove(companion.id)
                dismiss()
            }
        } message: {
            Text(isCurrent
                 ? "\(companion.name) and its artwork will be deleted, and Sprout becomes your companion again."
                 : "\(companion.name) and its artwork will be deleted. This can't be undone.")
        }
        .sheet(isPresented: $showingStudio) { CompanionStudioView() }
    }
}

/// The companion's species in a capsule of its card color, readable in light and dark mode.
private struct SpeciesBadge: View {
    let text: String
    let tint: Color
    let font: Font

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Text(text)
            .font(font)
            // Darken the tint on light backgrounds and lighten it on dark ones, so it always contrasts.
            .foregroundStyle(tint.mix(with: colorScheme == .dark ? .white : .black, by: colorScheme == .dark ? 0.55 : 0.45))
            .lineLimit(1)
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(tint.opacity(colorScheme == .dark ? 0.28 : 0.2), in: Capsule())
    }
}

private struct StatTile: View {
    let value: String
    let label: String
    let icon: String

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.accent)
            Text(value)
                .font(.system(.title3, design: .rounded, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.system(.caption2, design: .rounded))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 92)
        .padding(.horizontal, 6)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
