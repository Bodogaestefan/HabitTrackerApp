import SwiftUI
import SwiftData

struct HabitDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let habit: Habit

    @State private var showingEditSheet = false
    @State private var showingDeleteConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(habit.name)
                .font(.largeTitle)
                .bold()

            if let description = habit.habitDescription, !description.isEmpty {
                Text(description)
                    .foregroundStyle(.secondary)
            }

            HStack {
                Text("\(habit.currentStreak)")
                    .font(.system(size: 40, weight: .bold))
                Text("day streak")
                    .foregroundStyle(.secondary)
            }

            HabitCalendarView(habit: habit)

            Spacer()
        }
        .padding()
        .navigationTitle("Habit")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                NavigationLink(destination: HabitStatsView(habit: habit)) {
                    Image(systemName: "chart.bar")
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button(action: { showingEditSheet = true }) {
                        Label("Edit", systemImage: "pencil")
                    }
                    Button(role: .destructive, action: { showingDeleteConfirmation = true }) {
                        Label("Delete", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showingEditSheet) {
            AddHabitView(habitToEdit: habit)
        }
        .confirmationDialog(
            "Delete \"\(habit.name)\"?",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                NotificationManager.cancel(for: habit)
                modelContext.delete(habit)
                WidgetRefresher.reloadAll(after: modelContext)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will also delete all logged days for this habit. This can't be undone.")
        }
    }
}
