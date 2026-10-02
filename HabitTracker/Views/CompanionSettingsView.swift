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

    private let columns = Array(repeating: GridItem(.flexible()), count: 3)

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Give your companion a name", text: $name)
                }

                Section("Species") {
                    ForEach(CompanionSpecies.allCases) { species in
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
}
