import Foundation

enum CompanionProgress {
    static func totalCompletions(across habits: [Habit]) -> Int {
        habits.reduce(0) { $0 + $1.logs.count }
    }

    static func currentTier(for totalCompletions: Int) -> Int {
        var tier = 1
        for scheme in CompanionColorScheme.allCases.sorted(by: { $0.unlockThreshold < $1.unlockThreshold }) {
            if totalCompletions >= scheme.unlockThreshold {
                tier = scheme.tier
            }
        }
        return tier
    }

    static func progressToNextTier(totalCompletions: Int) -> (current: Int, needed: Int, nextSkin: CompanionColorScheme?)? {
        let sorted = CompanionColorScheme.allCases.sorted(by: { $0.tier < $1.tier })
        guard let next = sorted.first(where: { $0.unlockThreshold > totalCompletions }) else { return nil }
        let previous = sorted.last(where: { $0.unlockThreshold <= totalCompletions })?.unlockThreshold ?? 0
        return (current: totalCompletions - previous, needed: next.unlockThreshold - previous, nextSkin: next)
    }

    /// Call this after any habit completion changes. Unlocks only ever move forward, never revoked.
    static func refreshUnlockedTier(habits: [Habit]) {
        let defaults = UserDefaults(suiteName: SharedModelContainer.appGroupID)
        let storedHighest = defaults?.integer(forKey: "companionHighestTier") ?? 1
        let earned = currentTier(for: totalCompletions(across: habits))
        if earned > storedHighest {
            defaults?.set(earned, forKey: "companionHighestTier")
        }
    }

    static func highestUnlockedTier() -> Int {
        let defaults = UserDefaults(suiteName: SharedModelContainer.appGroupID)
        let stored = defaults?.integer(forKey: "companionHighestTier") ?? 0
        return max(stored, 1)
    }
}
