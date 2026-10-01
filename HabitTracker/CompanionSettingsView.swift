import SwiftUI

struct CompanionSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("companionSpecies", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var speciesRaw: String = CompanionSpecies.cat.rawValue
    @AppStorage("companionName", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var name: String = ""
    @AppStorage("companionColorScheme", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var colorSchemeRaw: String = CompanionColorScheme.classic.rawValue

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

                Section("Color scheme") {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(CompanionColorScheme.allCases) { scheme in
                            Button {
                                colorSchemeRaw = scheme.rawValue
                                WidgetRefresher.reloadAll()
                            } label: {
                                VStack(spacing: 6) {
                                    Circle()
                                        .fill(scheme.swatch)
                                        .frame(width: 44, height: 44)
                                        .overlay {
                                            if colorSchemeRaw == scheme.rawValue {
                                                Circle().stroke(.primary, lineWidth: 2).padding(-4)
                                            }
                                        }
                                    Text(scheme.displayName)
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
