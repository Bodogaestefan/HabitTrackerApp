import SwiftUI
import SwiftData

struct ContentView: View {
    @Query(sort: \Habit.createdAt) private var habits: [Habit]
    @State private var showingCompanionStudio = false
    @State private var showingAddHabit = false
    @State private var showingPaywall = false
    @StateObject private var store = StoreService.shared

    private var mood: CompanionMood { CompanionMood.calculate(from: habits) }
    private var totalLogs: Int { habits.reduce(0) { $0 + $1.logs.count } }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    // Companion scene card
                    ZStack {
                        MoodSceneView(mood: mood)
                        CompanionView(mood: mood, activityCount: totalLogs)
                            .transaction { $0.animation = nil }
                    }
                    .frame(height: 200)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .shadow(color: .black.opacity(0.25), radius: 12, x: 0, y: 6)
                    .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .onTapGesture { showingCompanionStudio = true }
                    .padding(.vertical, 4)

                    ForEach(habits) { habit in
                        NavigationLink(value: habit) {
                            HabitRow(habit: habit)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .background(Theme.backgroundGradient)
            .scrollContentBackground(.hidden)
            .navigationDestination(for: Habit.self) { HabitDetailView(habit: $0) }
            .toolbar {
                if !store.isPro {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showingPaywall = true } label: {
                            Label("Upgrade to Pro", systemImage: "crown.fill")
                        }
                        .tint(Theme.accent)
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(action: addHabit) {
                        Label("Add Habit", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddHabit) { AddHabitView() }
            .sheet(isPresented: $showingCompanionStudio) { CompanionStudioView() }
            .sheet(isPresented: $showingPaywall) { PaywallView() }
            .task { await NotificationManager.rescheduleAll(habits) }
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

    /// The free version tracks up to `AppInfo.freeHabitLimit` habits; beyond that, offer Pro.
    private func addHabit() {
        if store.isPro || habits.count < AppInfo.freeHabitLimit {
            showingAddHabit = true
        } else {
            showingPaywall = true
        }
    }
}
