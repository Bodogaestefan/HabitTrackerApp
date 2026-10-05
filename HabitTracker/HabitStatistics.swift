import Foundation

/// Everything the stats screen shows for one habit over a period, computed in one pass.
///
/// Rates are always "completed ÷ planned days", so weeks with different schedules compare fairly,
/// and days before the habit existed or when it isn't scheduled never count against it.
struct HabitStatistics {
    enum Period: String, CaseIterable, Identifiable {
        case month = "30 Days"
        case quarter = "90 Days"
        case year = "Year"

        var id: String { rawValue }

        var days: Int {
            switch self {
            case .month: return 30
            case .quarter: return 90
            case .year: return 365
            }
        }

        /// Trend bars are weeks for the shorter periods and months for the year.
        var bucket: Calendar.Component { self == .year ? .month : .weekOfYear }

        var previousLabel: String {
            switch self {
            case .month: return "previous 30 days"
            case .quarter: return "previous 90 days"
            case .year: return "previous year"
            }
        }
    }

    enum DayStatus {
        case done, missed, pending, rest, inactive
    }

    struct Bucket: Identifiable {
        let start: Date
        let done: Int
        let planned: Int
        var id: Date { start }
        var rate: Double? { planned == 0 ? nil : Double(done) / Double(planned) }
    }

    struct WeekdayRate: Identifiable {
        let weekday: Int
        let symbol: String
        let done: Int
        let planned: Int
        var id: Int { weekday }
        var rate: Double? { planned == 0 ? nil : Double(done) / Double(planned) }
    }

    let period: Period
    let done: Int
    let planned: Int
    let previousRate: Double?
    let buckets: [Bucket]
    let weekdays: [WeekdayRate]
    /// For counter habits: the average amount logged on planned days.
    let averageCount: Double?
    let target: Int
    let unit: String?

    private let calendar: Calendar
    private let today: Date
    private let createdAt: Date
    private let counts: [Date: Int]
    private let isScheduled: (Date) -> Bool

    var rate: Double? { planned == 0 ? nil : Double(done) / Double(planned) }

    /// Change in completion rate versus the previous period, in percentage points.
    var change: Int? {
        guard let rate, let previousRate else { return nil }
        return Int(((rate - previousRate) * 100).rounded())
    }

    var bestWeekday: WeekdayRate? { weekdays.filter { $0.rate != nil }.max { $0.rate! < $1.rate! } }
    var worstWeekday: WeekdayRate? { weekdays.filter { $0.rate != nil }.min { $0.rate! < $1.rate! } }

    init(habit: Habit, period: Period, today: Date = .now, calendar: Calendar = .current) {
        self.init(
            logDates: habit.logs.map(\.completedOn),
            createdAt: habit.createdAt,
            target: max(habit.targetCount, 1),
            unit: habit.countUnit,
            period: period,
            today: today,
            calendar: calendar,
            isScheduled: habit.isScheduled(on:)
        )
    }

    init(logDates: [Date], createdAt: Date, target: Int, unit: String?, period: Period,
         today: Date, calendar: Calendar, isScheduled: @escaping (Date) -> Bool) {
        self.period = period
        self.target = target
        self.unit = unit
        self.calendar = calendar
        self.today = calendar.startOfDay(for: today)
        self.createdAt = calendar.startOfDay(for: createdAt)
        self.isScheduled = isScheduled
        self.counts = Dictionary(grouping: logDates) { calendar.startOfDay(for: $0) }.mapValues(\.count)

        let days = Self.days(endingOn: self.today, count: period.days, calendar: calendar)
        let previousEnd = calendar.date(byAdding: .day, value: -period.days, to: self.today)!
        let previousDays = Self.days(endingOn: previousEnd, count: period.days, calendar: calendar)

        var done = 0, planned = 0, countTotal = 0
        var bucketTotals: [Date: (done: Int, planned: Int)] = [:]
        var weekdayTotals: [Int: (done: Int, planned: Int)] = [:]
        for day in days {
            let status = Self.status(of: day, today: self.today, createdAt: self.createdAt, counts: counts, target: target, isScheduled: isScheduled)
            // Today only counts once it's done, so an unfinished morning doesn't drag the numbers down.
            guard status == .done || status == .missed else { continue }
            let isDone = status == .done
            planned += 1
            done += isDone ? 1 : 0
            countTotal += min(counts[day] ?? 0, target)

            let bucketStart = calendar.dateInterval(of: period.bucket, for: day)!.start
            bucketTotals[bucketStart, default: (0, 0)].planned += 1
            bucketTotals[bucketStart, default: (0, 0)].done += isDone ? 1 : 0

            let weekday = calendar.component(.weekday, from: day)
            weekdayTotals[weekday, default: (0, 0)].planned += 1
            weekdayTotals[weekday, default: (0, 0)].done += isDone ? 1 : 0
        }
        self.done = done
        self.planned = planned
        self.averageCount = target > 1 && planned > 0 ? Double(countTotal) / Double(planned) : nil

        var previousDone = 0, previousPlanned = 0
        for day in previousDays {
            let status = Self.status(of: day, today: self.today, createdAt: self.createdAt, counts: counts, target: target, isScheduled: isScheduled)
            guard status == .done || status == .missed else { continue }
            previousPlanned += 1
            previousDone += status == .done ? 1 : 0
        }
        self.previousRate = previousPlanned == 0 ? nil : Double(previousDone) / Double(previousPlanned)

        self.buckets = bucketTotals.keys.sorted().map { Bucket(start: $0, done: bucketTotals[$0]!.done, planned: bucketTotals[$0]!.planned) }

        let symbols = calendar.shortWeekdaySymbols
        self.weekdays = (0..<7).map { offset in
            let weekday = (calendar.firstWeekday - 1 + offset) % 7 + 1
            let totals = weekdayTotals[weekday] ?? (0, 0)
            return WeekdayRate(weekday: weekday, symbol: symbols[weekday - 1], done: totals.done, planned: totals.planned)
        }
    }

    /// The status of each day in the last `weeks` calendar weeks, column by column (oldest week first),
    /// each column ordered by the locale's first weekday. Days after today are nil.
    func heatmap(weeks: Int) -> [[DayStatus?]] {
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)!.start
        return (0..<weeks).reversed().map { weeksAgo in
            let weekStart = calendar.date(byAdding: .weekOfYear, value: -weeksAgo, to: thisWeek)!
            return (0..<7).map { offset in
                let day = calendar.date(byAdding: .day, value: offset, to: weekStart)!
                guard day <= today else { return nil }
                return Self.status(of: day, today: today, createdAt: createdAt, counts: counts, target: target, isScheduled: isScheduled)
            }
        }
    }

    private static func days(endingOn end: Date, count: Int, calendar: Calendar) -> [Date] {
        (0..<count).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: end) }
    }

    private static func status(of day: Date, today: Date, createdAt: Date, counts: [Date: Int], target: Int,
                               isScheduled: (Date) -> Bool) -> DayStatus {
        if day < createdAt { return .inactive }
        if !isScheduled(day) { return .rest }
        if (counts[day] ?? 0) >= target { return .done }
        return day == today ? .pending : .missed
    }
}
