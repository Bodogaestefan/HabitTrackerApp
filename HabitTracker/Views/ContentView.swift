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
    @State private var showingAddHabit = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ZStack {
                        MoodSceneView(mood: mood)
                            .frame(height: 160)
                        CompanionView(species: species, mood: mood, name: companionName, colorScheme: colorScheme)
                            .id("\(speciesRaw)_\(companionName)_\(colorSchemeRaw)")
                            .transaction { transaction in
                                transaction.animation = nil
                            }
                    }
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                    .onTapGesture { showingCompanionSettings = true }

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
            .navigationDestination(for: Habit.self) { habit in
                HabitDetailView(habit: habit)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: { showingAddHabit = true }) {
                        Label("Add Habit", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddHabit) {
                AddHabitView()
            }
            .sheet(isPresented: $showingCompanionSettings) {
                CompanionSettingsView()
            }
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
