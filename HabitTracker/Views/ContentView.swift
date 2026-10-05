import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Habit.createdAt) private var habits: [Habit]
    @AppStorage("companionSpecies", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var speciesRaw: String = CompanionSpecies.cat.rawValue
    @State private var showingCompanionSettings = false
    @AppStorage("companionName", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var companionName: String = ""
    @AppStorage("companionColorScheme", store: UserDefaults(suiteName: SharedModelContainer.appGroupID))
    private var colorSchemeRaw: String = CompanionColorScheme.classic.rawValue

    private var colorScheme: CompanionColorScheme { CompanionColorScheme(rawValue: colorSchemeRaw) ?? .classic }
    private var species: CompanionSpecies { CompanionSpecies(rawValue: speciesRaw) ?? .cat }
    private var mood: CompanionMood { CompanionMood.calculate(from: habits) }
    private var totalLogs: Int { habits.reduce(0) { $0 + $1.logs.count } }
    @State private var showingAddHabit = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    // Companion scene card
                    ZStack {
                        MoodSceneView(mood: mood)
                        CompanionView(species: species, mood: mood, name: companionName, colorScheme: colorScheme, activityCount: totalLogs)
                            .id("\(speciesRaw)_\(companionName)_\(colorSchemeRaw)")
                            .transaction { $0.animation = nil }
                    }
                    .frame(height: 200)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .shadow(color: .black.opacity(0.25), radius: 12, x: 0, y: 6)
                    .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .onTapGesture { showingCompanionSettings = true }
                    .padding(.vertical, 4)

                    ForEach(habits) { habit in
                        NavigationLink(value: habit) {
                            HabitRow(habit: habit)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .onChange(of: habits.map { $0.logs.count }) { _, _ in
                    CompanionProgress.refreshUnlockedTier(habits: habits)
                }
                .padding(16)
            }
            .background(Theme.backgroundGradient)
            .scrollContentBackground(.hidden)
            .navigationDestination(for: Habit.self) { HabitDetailView(habit: $0) }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showingAddHabit = true } label: {
                        Label("Add Habit", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddHabit) { AddHabitView() }
            .sheet(isPresented: $showingCompanionSettings) { CompanionSettingsView() }
            .task { await CustomCharacterManager.shared.upgradeLegacyAvatarIfNeeded() }
            .overlay {
                if habits.isEmpty {
                    ContentUnavailableView(
                        "No Habits Yet",
                        systemImage: "checkmark.circle",
                        description: Text("Tap + to add your first habit")
                    )
                }
            }
        }
    }

    private func deleteHabits(offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(habits[index])
        }
    }
}
