import SwiftUI
import SwiftData

struct ContentView: View {
    @Query(sort: \Habit.createdAt) private var habits: [Habit]
    @State private var showingCollection = false
    @State private var showingAddHabit = false
    @State private var showingPaywall = false
    @State private var showingCoach = false
    @State private var showingSettings = false
    private let settings = AppSettings.shared
    @StateObject private var store = StoreService.shared

    private var mood: CompanionMood { CompanionMood.calculate(from: habits) }
    private var totalLogs: Int { habits.reduce(0) { $0 + $1.logs.count } }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    if settings.showsCompanion {
                        // Companion scene card
                        ZStack {
                            MoodSceneView(mood: mood)
                            CompanionView(mood: mood, activityCount: totalLogs)
                                .transaction { $0.animation = nil }
                        }
                        .frame(height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .shadow(color: .black.opacity(0.12), radius: 12, x: 0, y: 4)
                        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .onTapGesture { showingCollection = true }
                        .padding(.vertical, 4)
                    }

                    ForEach(habits) { habit in
                        NavigationLink(value: habit) {
                            HabitRow(habit: habit)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .background(Theme.background)
            .scrollContentBackground(.hidden)
            .navigationTitle("Today")
            .navigationDestination(for: Habit.self) { HabitDetailView(habit: $0) }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showingSettings = true } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
                if !store.isPro {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showingPaywall = true } label: {
                            Label("Upgrade to Pro", systemImage: "crown.fill")
                        }
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { showingCoach = true } label: {
                        Label("Habit Coach", systemImage: "wand.and.sparkles")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(action: addHabit) {
                        Label("Add Habit", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddHabit) { AddHabitView() }
            .sheet(isPresented: $showingCollection) { CompanionCollectionView() }
            .sheet(isPresented: $showingPaywall) { PaywallView() }
            .sheet(isPresented: $showingCoach) { HabitCoachView() }
            .sheet(isPresented: $showingSettings) { SettingsView() }
            .task { await NotificationManager.rescheduleAll(habits) }
            .overlay {
                if habits.isEmpty {
                    ContentUnavailableView {
                        Label("No Habits Yet", systemImage: "checkmark.circle")
                    } description: {
                        Text("Tap + to add a habit, or tell the Habit Coach what you want to achieve.")
                    } actions: {
                        Button {
                            showingCoach = true
                        } label: {
                            Label("Ask the Habit Coach", systemImage: "wand.and.sparkles")
                        }
                        .buttonStyle(.borderedProminent)
                    }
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
