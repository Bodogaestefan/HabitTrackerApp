import SwiftUI
import Charts

struct HabitStatsView: View {
    let habit: Habit

    private struct WeeklyCount: Identifiable {
        let id = UUID()
        let weekStart: Date
        let count: Int
    }

    private var weeklyCounts: [WeeklyCount] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let thisWeekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return [] }

        var results: [WeeklyCount] = []
        for weekOffset in -7...0 {
            guard let weekStart = calendar.date(byAdding: .weekOfYear, value: weekOffset, to: thisWeekStart),
                  let weekInterval = calendar.dateInterval(of: .weekOfYear, for: weekStart)
            else { continue }

            let count = habit.logs.filter { weekInterval.contains($0.completedOn) }.count
            results.append(WeeklyCount(weekStart: weekStart, count: count))
        }
        return results
    }

    private var last30DaysCompletionRate: Double {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let startDate = calendar.date(byAdding: .day, value: -29, to: today) else { return 0 }

        let completedDates = Set(habit.logs.map { calendar.startOfDay(for: $0.completedOn) })
        let daysInRange = (0..<30).compactMap { calendar.date(byAdding: .day, value: $0, to: startDate) }
        let completedInRange = daysInRange.filter { completedDates.contains($0) }

        return daysInRange.isEmpty ? 0 : Double(completedInRange.count) / Double(daysInRange.count)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(spacing: 16) {
                    statCard(title: "Current Streak", value: "\(habit.currentStreak)", accent: Theme.mint)
                    statCard(title: "Longest Streak", value: "\(habit.longestStreak)", accent: Theme.amber)
                }

                statCard(title: "Last 30 Days", value: "\(Int(last30DaysCompletionRate * 100))%", accent: last30DaysCompletionRate > 0.7 ? Theme.mint : (last30DaysCompletionRate > 0.4 ? Theme.amber : Theme.coral), fullWidth: true)

                VStack(alignment: .leading) {
                    Text("Completions per week")
                        .font(.headline)

                    Chart(weeklyCounts) { week in
                        BarMark(
                            x: .value("Week", week.weekStart, unit: .weekOfYear),
                            y: .value("Completions", week.count)
                        )
                        .foregroundStyle(.green)
                    }
                    .frame(height: 200)
                }
            }
            .padding()
        }
        .navigationTitle("Stats")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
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
