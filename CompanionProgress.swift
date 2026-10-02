import Foundation

enum CompanionProgress {
    private static let lifetimeCompletionsKey = "companionLifetimeCompletions"
    private static let highestTierKey = "companionHighestTier"

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: SharedModelContainer.appGroupID)
    }

    static func totalCompletions(across habits: [Habit] = []) -> Int {
        let stored = defaults?.integer(forKey: lifetimeCompletionsKey) ?? 0
        let activeCount = habits.reduce(0) { $0 + $1.logs.count }
        let total = max(stored, activeCount)
        if total > stored {
            defaults?.set(total, forKey: lifetimeCompletionsKey)
        }
        return total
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

    /// Increments lifetime completions and updates the highest unlocked tier.
    static func recordCompletion(by count: Int = 1) {
        guard count > 0 else { return }
        let current = defaults?.integer(forKey: lifetimeCompletionsKey) ?? 0
        let updated = current + count
        defaults?.set(updated, forKey: lifetimeCompletionsKey)

        let storedHighest = defaults?.integer(forKey: highestTierKey) ?? 1
        let earned = currentTier(for: updated)
        if earned > storedHighest {
            defaults?.set(earned, forKey: highestTierKey)
        }
    }

    /// Call this after any habit completion changes. Unlocks only ever move forward, never revoked.
    static func refreshUnlockedTier(habits: [Habit]) {
        let total = totalCompletions(across: habits)
        let storedHighest = defaults?.integer(forKey: highestTierKey) ?? 1
        let earned = currentTier(for: total)
        if earned > storedHighest {
            defaults?.set(earned, forKey: highestTierKey)
        }
    }

    static func highestUnlockedTier() -> Int {
        let stored = defaults?.integer(forKey: highestTierKey) ?? 0
        return max(stored, 1)
    }
}
