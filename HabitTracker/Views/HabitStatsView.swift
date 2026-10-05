import SwiftUI
import Charts

struct HabitStatsView: View {
    let habit: Habit

    @StateObject private var store = StoreService.shared
    @State private var showingPaywall = false

    private struct WeeklyCount: Identifiable {
        let id = UUID()
        let weekStart: Date
        let count: Int
    }

    /// Completed days in each of the last 8 weeks. Counter habits count a day once its target is reached.
    private var weeklyCounts: [WeeklyCount] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let thisWeekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return [] }

        return (-7...0).compactMap { weekOffset in
            guard let weekStart = calendar.date(byAdding: .weekOfYear, value: weekOffset, to: thisWeekStart) else { return nil }
            let completed = (0..<7)
                .compactMap { calendar.date(byAdding: .day, value: $0, to: weekStart) }
                .filter { $0 <= today && habit.isCompleted(on: $0) }
                .count
            return WeeklyCount(weekStart: weekStart, count: completed)
        }
    }

    /// Share of scheduled days in the last 30 (since the habit was created) that were completed.
    private var last30DaysCompletionRate: Double {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let created = calendar.startOfDay(for: habit.createdAt)
        let scheduledDays = (0..<30)
            .compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
            .filter { $0 >= created && habit.isScheduled(on: $0) }
        guard !scheduledDays.isEmpty else { return 0 }
        return Double(scheduledDays.filter { habit.isCompleted(on: $0) }.count) / Double(scheduledDays.count)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(spacing: 16) {
                    statCard(title: "Current Streak", value: "\(habit.currentStreak)", accent: Theme.mint)
                    statCard(title: "Longest Streak", value: "\(habit.longestStreak)", accent: Theme.amber)
                }

                proStats
                    .blur(radius: store.isPro ? 0 : 10)
                    .allowsHitTesting(store.isPro)
                    .accessibilityHidden(!store.isPro)
                    .overlay {
                        if !store.isPro {
                            unlockCard
                        }
                    }
            }
            .padding()
        }
        .navigationTitle("Stats")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingPaywall) { PaywallView() }
    }

    /// The 30-day rate and weekly chart, part of Pro.
    private var proStats: some View {
        VStack(alignment: .leading, spacing: 24) {
            statCard(title: "Last 30 Days", value: "\(Int(last30DaysCompletionRate * 100))%", accent: last30DaysCompletionRate > 0.7 ? Theme.mint : (last30DaysCompletionRate > 0.4 ? Theme.amber : Theme.coral), fullWidth: true)

            VStack(alignment: .leading) {
                Text("Completed days per week")
                    .font(.headline)

                Chart(weeklyCounts) { week in
                    BarMark(
                        x: .value("Week", week.weekStart, unit: .weekOfYear),
                        y: .value("Completions", week.count)
                    )
                    .foregroundStyle(Theme.mint.gradient)
                    .cornerRadius(4)
                }
                .frame(height: 200)
            }
        }
    }

    private var unlockCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "chart.bar.xaxis")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(Theme.accent)
            Text("See your trends with Pro")
                .font(.system(.headline, design: .rounded))
            Text("Weekly charts and 30-day completion for every habit.")
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Unlock Pro") { showingPaywall = true }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
        }
        .padding(20)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.horizontal, 24)
    }

    private func statCard(title: String, value: String, accent: Color = Theme.mint, fullWidth: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(value)
                .font(.system(.title, design: .rounded, weight: .bold))
                .foregroundStyle(accent)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: fullWidth ? .infinity : nil, alignment: .leading)
        .cardStyle()
    }
}
