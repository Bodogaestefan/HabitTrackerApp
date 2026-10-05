import SwiftUI
import _SwiftData_SwiftUI

struct CompanionSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Query
    private var habits: [Habit]
    @AppStorage("companionSpecies", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var speciesRaw: String = CompanionSpecies.cat.rawValue
    @AppStorage("companionName", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var name: String = ""
    @AppStorage("companionColorScheme", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var colorSchemeRaw: String = CompanionColorScheme.classic.rawValue
    @AppStorage("companionLifetimeCompletions", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var storedLifetimeCompletions: Int = 0
    @AppStorage("companionHighestTier", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var storedHighestTier: Int = 1

    @State private var showingCharacterCreation = false
    @State private var customCharData: CustomCharacterData = CustomCharacterManager.shared.loadCustomCharacter()
    @State private var customAvatarImage: UIImage? = CustomCharacterManager.shared.loadCustomImage()

    private let columns = Array(repeating: GridItem(.flexible()), count: 3)

    var body: some View {
        NavigationStack {
            Form {
                // Apple Intelligence Generation Callout
                Section {
                    Button {
                        showingCharacterCreation = true
                    } label: {
                        HStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [Color.pink, Color.purple, Color.blue, Theme.mint],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 42, height: 42)

                                Image(systemName: "wand.and.stars")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(.white)
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text("Character Studio")
                                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                                        .foregroundStyle(.primary)

                                    Text("Apple Intelligence")
                                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(Color.purple.opacity(0.18))
                                        .foregroundStyle(Color.purple)
                                        .clipShape(Capsule())
                                }

                                Text("Design a custom companion with prompts & AI")
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Companion Name") {
                    TextField("Give your companion a name", text: $name)
                }

                Section("Custom Character") {
                    Button {
                        speciesRaw = CompanionSpecies.custom.rawValue
                        if name.isEmpty {
                            name = customCharData.name
                        }
                        WidgetRefresher.reloadAll()
                    } label: {
                        HStack(spacing: 12) {
                            if let avatar = customAvatarImage {
                                Image(uiImage: avatar)
                                    .resizable()
                                    .aspectRatio(contentMode: CustomAvatarStore.isCutout ? .fit : .fill)
                                    .frame(width: 40, height: 40)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(Color.purple.opacity(0.5), lineWidth: 1.5)
                                    )
                            } else {
                                Image(systemName: customCharData.iconSymbol.isEmpty ? "sparkles" : customCharData.iconSymbol)
                                    .font(.system(size: 22))
                                    .foregroundStyle(Color.purple)
                                    .frame(width: 40)
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(customCharData.name.isEmpty ? "Custom Companion" : customCharData.name)
                                    .font(.system(.body, design: .rounded, weight: .medium))
                                    .foregroundStyle(.primary)
                                Text(customCharData.speciesTitle.isEmpty ? "AI Companion" : customCharData.speciesTitle)
                                    .font(.system(.caption2, design: .rounded))
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if speciesRaw == CompanionSpecies.custom.rawValue {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Theme.mint)
                            }

                            Button {
                                showingCharacterCreation = true
                            } label: {
                                Text("Edit")
                                    .font(.system(.caption, design: .rounded, weight: .semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Color.purple.opacity(0.14))
                                    .foregroundStyle(Color.purple)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.vertical, 2)
                    }
                }

                Section("Preset Species") {
                    ForEach(CompanionSpecies.allCases.filter { $0 != .custom }) { species in
                        Button {
                            speciesRaw = species.rawValue
                            WidgetRefresher.reloadAll()
                        } label: {
                            HStack {
                                Image(systemName: species.symbolName)
                                    .foregroundStyle(Theme.mint)
                                    .frame(width: 28)
                                Text(species.displayName)
                                    .foregroundStyle(.primary)
                                Spacer()
                                if speciesRaw == species.rawValue {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Theme.mint)
                                }
                            }
                        }
                    }
                }

                Section("Progress") {
                    let total = CompanionProgress.totalCompletions(across: habits)
                    let tier = CompanionProgress.highestUnlockedTier()
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Level \(tier) — \(CompanionColorScheme.allCases.first { $0.tier == tier }?.displayName ?? "Classic")")
                            .font(.headline)
                        if let progress = CompanionProgress.progressToNextTier(totalCompletions: total), let next = progress.nextSkin {
                            ProgressView(value: Double(progress.current), total: Double(progress.needed))
                                .tint(Theme.mint)
                            Text("\(progress.current)/\(progress.needed) to unlock \(next.displayName)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("Max level reached!")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Skins") {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(CompanionColorScheme.allCases.sorted(by: { $0.tier < $1.tier })) { scheme in
                            let unlocked = scheme.tier <= CompanionProgress.highestUnlockedTier()
                            Button {
                                guard unlocked else { return }
                                colorSchemeRaw = scheme.rawValue
                                WidgetRefresher.reloadAll()
                            } label: {
                                VStack(spacing: 6) {
                                    ZStack {
                                        Circle()
                                            .fill(unlocked ? AnyShapeStyle(scheme.swatch) : AnyShapeStyle(Color.gray.opacity(0.25)))
                                            .frame(width: 44, height: 44)
                                            .overlay {
                                                if colorSchemeRaw == scheme.rawValue {
                                                    Circle().stroke(.primary, lineWidth: 2).padding(-4)
                                                }
                                            }
                                        if !unlocked {
                                            Image(systemName: "lock.fill")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    Text(unlocked ? scheme.displayName : "Lv.\(scheme.tier)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
            .navigationTitle("Customize Companion")
            .onAppear {
                reloadCustomCharacterData()
            }
            .sheet(isPresented: $showingCharacterCreation, onDismiss: {
                reloadCustomCharacterData()
            }) {
                CharacterCreationView()
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        WidgetRefresher.reloadAll()
                        dismiss()
                    }
                }
            }
        }
    }

    private func reloadCustomCharacterData() {
        customCharData = CustomCharacterManager.shared.loadCustomCharacter()
        customAvatarImage = CustomCharacterManager.shared.loadCustomImage()
    }
}
