import SwiftUI
import Charts

/// How a habit is going: completion over a chosen period compared with the one before, streaks,
/// and, with Pro, the trend, the strongest weekdays, an activity heatmap and plain-language insights.
struct HabitStatsView: View {
    let habit: Habit

    @StateObject private var store = StoreService.shared
    @State private var showingPaywall = false
    @State private var period: HabitStatistics.Period = .month

    var body: some View {
        let stats = HabitStatistics(habit: habit, period: period)

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("Period", selection: $period) {
                    ForEach(HabitStatistics.Period.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                SummaryCard(stats: stats)

                HStack(spacing: 12) {
                    StreakCard(title: "Current streak", value: habit.currentStreak, icon: "flame.fill", color: Theme.streak)
                    StreakCard(title: "Best streak", value: habit.longestStreak, icon: "trophy.fill", color: Theme.caution)
                }

                VStack(spacing: 16) {
                    InsightsCard(insights: insights(from: stats))
                    TrendCard(stats: stats)
                    WeekdayCard(stats: stats)
                    HeatmapCard(columns: stats.heatmap(weeks: 20))
                }
                .blur(radius: store.isPro ? 0 : 10)
                .allowsHitTesting(store.isPro)
                .accessibilityHidden(!store.isPro)
                .overlay(alignment: .top) {
                    if !store.isPro {
                        unlockCard.padding(.top, 40)
                    }
                }
            }
            .padding()
            .animation(.snappy, value: period)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Stats")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingPaywall) { PaywallView() }
    }

    private var unlockCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(Theme.accent)
            Text("See what's working with Pro")
                .font(.system(.headline, design: .rounded))
            Text("Trends, your strongest days, a 20-week heatmap and personal insights.")
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Unlock Pro") { showingPaywall = true }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
        }
        .padding(20)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.horizontal, 12)
    }

    /// A few short takeaways, most useful first.
    private func insights(from stats: HabitStatistics) -> [Insight] {
        var insights: [Insight] = []
        if let change = stats.change, change != 0 {
            insights.append(Insight(
                icon: change > 0 ? "arrow.up.right" : "arrow.down.right",
                color: change > 0 ? Theme.accent : Theme.negative,
                text: "\(change > 0 ? "Up" : "Down") \(abs(change)) points from the \(stats.period.previousLabel)."
            ))
        }
        if let best = stats.bestWeekday, let worst = stats.worstWeekday, let bestRate = best.rate, let worstRate = worst.rate,
           bestRate - worstRate >= 0.2 {
            insights.append(Insight(
                icon: "calendar",
                color: Theme.accent,
                text: "Strongest on \(best.symbol) (\(percent(bestRate))), weakest on \(worst.symbol) (\(percent(worstRate))). Plan a little extra for \(worst.symbol)."
            ))
        }
        if let average = stats.averageCount {
            let unit = stats.unit.map { " \($0)" } ?? ""
            insights.append(Insight(
                icon: "gauge.with.dots.needle.67percent",
                color: Theme.caution,
                text: "On average \(average.formatted(.number.precision(.fractionLength(0...1))))\(unit) a day, of your \(stats.target)\(unit) goal."
            ))
        }
        if habit.currentStreak > 0, habit.currentStreak >= habit.longestStreak {
            insights.append(Insight(icon: "trophy.fill", color: Theme.streak, text: "You're on your best streak ever. Keep it going!"))
        } else if habit.longestStreak > habit.currentStreak, habit.longestStreak - habit.currentStreak <= 3 {
            insights.append(Insight(icon: "flame.fill", color: Theme.streak, text: "\(habit.longestStreak - habit.currentStreak + 1) more days beats your best streak."))
        }
        if insights.isEmpty {
            insights.append(Insight(icon: "sparkles", color: Theme.accent, text: "Keep logging and your patterns will show up here."))
        }
        return insights
    }
}

private func percent(_ rate: Double) -> String {
    "\(Int((rate * 100).rounded()))%"
}

private func color(for rate: Double) -> Color {
    rate >= 0.8 ? Theme.accent : (rate >= 0.5 ? Theme.caution : Theme.negative)
}

// MARK: - Cards

private struct Card<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(.headline, design: .rounded))
                if let subtitle {
                    Text(subtitle)
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct SummaryCard: View {
    let stats: HabitStatistics

    var body: some View {
        HStack(spacing: 18) {
            ZStack {
                Circle().stroke(Theme.accent.opacity(0.15), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: stats.rate ?? 0)
                    .stroke(color(for: stats.rate ?? 0), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(stats.rate.map(percent) ?? "–")
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .contentTransition(.numericText())
            }
            .frame(width: 92, height: 92)

            VStack(alignment: .leading, spacing: 6) {
                Text("Completion")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(stats.planned == 0 ? "No planned days yet" : "\(stats.done) of \(stats.planned) planned days")
                    .font(.system(.headline, design: .rounded))
                if let change = stats.change {
                    Label(change == 0 ? "Same as the \(stats.period.previousLabel)" : "\(change > 0 ? "+" : "")\(change) pts vs \(stats.period.previousLabel)",
                          systemImage: change > 0 ? "arrow.up.right" : (change < 0 ? "arrow.down.right" : "equal"))
                        .font(.system(.caption, design: .rounded, weight: .semibold))
                        .foregroundStyle(change > 0 ? Theme.accentText : (change < 0 ? Theme.negative : .secondary))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background((change > 0 ? Theme.accent : (change < 0 ? Theme.negative : .secondary)).opacity(0.14), in: Capsule())
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private struct StreakCard: View {
    let title: String
    let value: Int
    let icon: String
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 40, height: 40)
                .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 0) {
                Text("\(value) \(value == 1 ? "day" : "days")")
                    .font(.system(.headline, design: .rounded))
                Text(title)
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private struct Insight: Identifiable {
    let icon: String
    let color: Color
    let text: String
    var id: String { text }
}

private struct InsightsCard: View {
    let insights: [Insight]

    var body: some View {
        Card(title: "Insights") {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(insights) { insight in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: insight.icon)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(insight.color)
                            .frame(width: 28, height: 28)
                            .background(insight.color.opacity(0.14), in: Circle())
                        Text(insight.text)
                            .font(.system(.subheadline, design: .rounded))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

private struct TrendCard: View {
    let stats: HabitStatistics

    private var unitName: String { stats.period == .year ? "month" : "week" }

    var body: some View {
        Card(title: "Trend", subtitle: "Share of planned days completed each \(unitName)") {
            if stats.buckets.isEmpty {
                EmptyChartLabel()
            } else {
                Chart {
                    ForEach(stats.buckets) { bucket in
                        if let rate = bucket.rate {
                            BarMark(
                                x: .value(unitName.capitalized, bucket.start, unit: stats.period.bucket),
                                y: .value("Completed", rate * 100)
                            )
                            .foregroundStyle(color(for: rate).gradient)
                            .cornerRadius(5)
                            .accessibilityValue("\(percent(rate)), \(bucket.done) of \(bucket.planned) days")
                        }
                    }
                    if let rate = stats.rate {
                        RuleMark(y: .value("Average", rate * 100))
                            .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                            .foregroundStyle(Color.secondary)
                            .annotation(position: .top, alignment: .leading) {
                                Text("avg \(percent(rate))")
                                    .font(.system(.caption2, design: .rounded, weight: .semibold))
                                    .foregroundStyle(.secondary)
                            }
                    }
                }
                .chartYScale(domain: 0...100)
                .chartYAxis {
                    AxisMarks(values: [0, 50, 100]) { value in
                        AxisGridLine()
                        AxisValueLabel { Text("\(value.as(Int.self) ?? 0)%") }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: stats.period.bucket, count: stats.period == .quarter ? 3 : 1)) { _ in
                        AxisValueLabel(format: stats.period == .year ? .dateTime.month(.narrow) : .dateTime.month(.abbreviated).day(), centered: true)
                    }
                }
                .frame(height: 180)
            }
        }
    }
}

private struct WeekdayCard: View {
    let stats: HabitStatistics

    var body: some View {
        Card(title: "Best days", subtitle: "Completion by day of the week") {
            if stats.weekdays.allSatisfy({ $0.rate == nil }) {
                EmptyChartLabel()
            } else {
                Chart(stats.weekdays) { day in
                    BarMark(
                        x: .value("Day", day.symbol),
                        y: .value("Completed", (day.rate ?? 0) * 100)
                    )
                    .foregroundStyle(day.rate != nil && day.rate == stats.bestWeekday?.rate ? AnyShapeStyle(Theme.accent.gradient) : AnyShapeStyle(Theme.accent.opacity(0.35)))
                    .cornerRadius(5)
                    .annotation(position: .top) {
                        Text(day.rate.map(percent) ?? "–")
                            .font(.system(.caption2, design: .rounded, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
                .chartYScale(domain: 0...115)
                .chartYAxis(.hidden)
                .chartXAxis {
                    AxisMarks { _ in AxisValueLabel() }
                }
                .frame(height: 150)
            }
        }
    }
}

private struct HeatmapCard: View {
    let columns: [[HabitStatistics.DayStatus?]]

    var body: some View {
        Card(title: "Last 20 weeks") {
            heatmap

            HStack(spacing: 14) {
                LegendDot(color: Theme.accent, label: "Done")
                LegendDot(color: Theme.negative.opacity(0.45), label: "Missed")
                LegendDot(color: Color.secondary.opacity(0.15), label: "Rest day")
            }
            .font(.system(.caption2, design: .rounded))
            .foregroundStyle(.secondary)
        }
    }

    private var heatmap: some View {
        GeometryReader { proxy in
            let spacing: CGFloat = 3
            let labelWidth: CGFloat = 12
            let side = (proxy.size.width - labelWidth - spacing * CGFloat(columns.count)) / CGFloat(columns.count)
            HStack(alignment: .top, spacing: spacing) {
                // Every other weekday's initial, lined up with the rows.
                VStack(spacing: spacing) {
                    ForEach(0..<7, id: \.self) { row in
                        Text(row.isMultiple(of: 2) ? weekdayInitial(row) : "")
                            .font(.system(size: 9, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                            .frame(width: labelWidth, height: side)
                    }
                }
                ForEach(columns.indices, id: \.self) { column in
                    VStack(spacing: spacing) {
                        ForEach(0..<7, id: \.self) { row in
                            RoundedRectangle(cornerRadius: side * 0.25, style: .continuous)
                                .fill(fill(for: columns[column][row]))
                                .overlay {
                                    if columns[column][row] == .pending {
                                        RoundedRectangle(cornerRadius: side * 0.25, style: .continuous)
                                            .stroke(Theme.accent, lineWidth: 1.5)
                                    }
                                }
                                .frame(width: side, height: side)
                        }
                    }
                }
            }
        }
        .aspectRatio(CGFloat(columns.count) / 7 * 1.03, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func weekdayInitial(_ row: Int) -> String {
        let calendar = Calendar.current
        return calendar.veryShortWeekdaySymbols[(calendar.firstWeekday - 1 + row) % 7]
    }

    private func fill(for status: HabitStatistics.DayStatus?) -> Color {
        switch status {
        case .done: return Theme.accent
        case .missed: return Theme.negative.opacity(0.45)
        case .rest: return Color.secondary.opacity(0.15)
        case .inactive: return Color.secondary.opacity(0.06)
        case .pending, nil: return .clear
        }
    }
}

private struct LegendDot: View {
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2, style: .continuous).fill(color).frame(width: 10, height: 10)
            Text(label)
        }
    }
}

private struct EmptyChartLabel: View {
    var body: some View {
        Text("Not enough data yet")
            .font(.system(.footnote, design: .rounded))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 100)
    }
}
