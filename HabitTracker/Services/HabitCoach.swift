import Combine
import Foundation
import FoundationModels
import UIKit

/// A habit the coach suggests, ready to be added.
struct HabitIdea: Identifiable, Equatable {
    var id = UUID()
    var name: String
    var reason: String
    var schedule: String
    var dailyTarget: Int
    var unit: String
    var symbol: String

    /// Weekday numbers (1 = Sunday) for `Habit.scheduledWeekdays`; empty means every day.
    var weekdays: [Int] {
        switch schedule {
        case CoachSchedule.weekdays: return [2, 3, 4, 5, 6]
        case CoachSchedule.weekends: return [1, 7]
        case CoachSchedule.monWedFri: return [2, 4, 6]
        case CoachSchedule.tueThuSat: return [3, 5, 7]
        default: return []
        }
    }

    var summary: String {
        let when = schedule == CoachSchedule.everyDay ? "Every day" : schedule.prefix(1).uppercased() + schedule.dropFirst()
        guard dailyTarget > 1 else { return when }
        return "\(when) · \(dailyTarget) \(unit.isEmpty ? "times" : unit)"
    }

    func makeHabit() -> Habit {
        Habit(
            name: name,
            habitDescription: reason,
            scheduledWeekdays: weekdays,
            habitType: dailyTarget > 1 ? .counter : .binary,
            targetCount: max(dailyTarget, 1),
            countUnit: dailyTarget > 1 && !unit.isEmpty ? unit : nil
        )
    }
}

/// The schedules the coach can choose from; each maps to `Habit.scheduledWeekdays`.
enum CoachSchedule {
    static let everyDay = "every day"
    static let weekdays = "weekdays"
    static let weekends = "weekends"
    static let monWedFri = "Mon, Wed, Fri"
    static let tueThuSat = "Tue, Thu, Sat"
    static let all = [everyDay, weekdays, weekends, monWedFri, tueThuSat]
}

/// What the model returns for each turn. Fields are generated in order: the reply first, then the habits.
@Generable(description: "The habit coach's reply to the user")
private struct CoachReply {
    @Guide(description: "1 to 3 warm, encouraging sentences that respond to what the user said. No lists and no habit details here; habits go in suggestions.")
    var message: String

    @Guide(description: "2 to 4 habits that build toward the user's goal, or an empty list when asking a clarifying question", .maximumCount(4))
    var suggestions: [CoachHabit]
}

@Generable(description: "One small, concrete habit")
private struct CoachHabit {
    @Guide(description: "Starts with a verb, specific and small enough to do on a busy day, under 40 characters, e.g. Walk for 15 minutes")
    var name: String

    @Guide(description: "One short sentence on how this habit moves the user toward their goal")
    var reason: String

    @Guide(description: "When to do it", .anyOf(CoachSchedule.all))
    var schedule: String

    @Guide(description: "Times per day: 1 for yes-or-no habits, more only for countable ones like glasses of water", .range(1...12))
    var dailyTarget: Int

    @Guide(description: "What is counted when dailyTarget is above 1, in plural (glasses, pages); empty otherwise")
    var unit: String

    @Guide(description: "An SF Symbol name that fits, e.g. figure.walk, drop.fill, book.fill, bed.double.fill, brain.head.profile, fork.knife, dumbbell.fill")
    var symbol: String
}

/// A chat with the on-device Apple Intelligence model about the user's goals, which answers with habits.
@MainActor
final class HabitCoach: ObservableObject {
    struct Message: Identifiable, Equatable {
        enum Role { case user, coach }
        let id = UUID()
        let role: Role
        var text: String
        var ideas: [HabitIdea] = []
        var isStreaming = false
    }

    @Published private(set) var messages: [Message] = []
    @Published private(set) var isResponding = false

    static let starterPrompts = [
        "I want to sleep better",
        "Get fit enough to run a 5K",
        "Feel less stressed at work",
        "Learn Spanish this year",
        "Spend less time on my phone"
    ]

    private var session: LanguageModelSession?
    /// Whether the current conversation runs on the larger Private Cloud Compute model.
    private var sessionIsCloud = false

    /// Why the coach can't run on this device, or nil if it can.
    var unavailableReason: String? {
        if IntelligenceModel.isAvailable() { return nil }
        switch SystemLanguageModel.default.availability {
        case .available:
            return nil
        case .unavailable(.deviceNotEligible):
            return "The Habit Coach uses Apple Intelligence, which isn't available on this iPhone."
        case .unavailable(.appleIntelligenceNotEnabled):
            return "Turn on Apple Intelligence in Settings to chat with the Habit Coach."
        case .unavailable(.modelNotReady):
            return "Apple Intelligence is still getting ready. Try again in a little while."
        case .unavailable:
            return "The Habit Coach isn't available right now."
        }
    }

    /// Sends the user's message and streams the coach's reply. `existingHabits` keeps it from repeating them.
    func send(_ text: String, existingHabits: [String]) async {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isResponding, unavailableReason == nil else { return }

        messages.append(Message(role: .user, text: text))
        messages.append(Message(role: .coach, text: "", isStreaming: true))
        isResponding = true
        defer {
            isResponding = false
            if let last = messages.indices.last { messages[last].isStreaming = false }
        }

        let prompt = Self.prompt(for: text, existingHabits: existingHabits)
        do {
            try await stream(prompt)
        } catch LanguageModelSession.GenerationError.exceededContextWindowSize {
            // The conversation outgrew the model's memory: start fresh and answer this message on its own.
            session = nil
            await retry(prompt)
        } catch where sessionIsCloud && IntelligenceModel.shouldFallBack(after: error) {
            // The cloud model is unreachable or out of quota: carry on with the on-device model.
            print("Habit Coach falling back to the on-device model: \(error)")
            session = IntelligenceModel.makeLocalSession(instructions: Self.instructions)
            sessionIsCloud = false
            await retry(prompt)
        } catch {
            showError(error)
        }
    }

    private func retry(_ prompt: String) async {
        do {
            try await stream(prompt)
        } catch {
            showError(error)
        }
    }

    func startOver() {
        session = nil
        messages.removeAll()
    }

    private func stream(_ prompt: String) async throws {
        let session: LanguageModelSession
        if let existing = self.session {
            session = existing
        } else {
            guard let fresh = IntelligenceModel.makeSession(instructions: Self.instructions) else {
                throw IntelligenceModel.Failure.unavailable
            }
            session = fresh
            sessionIsCloud = IntelligenceModel.usesCloud
        }
        self.session = session
        let index = messages.count - 1

        for try await snapshot in session.streamResponse(to: prompt, generating: CoachReply.self) {
            let partial = snapshot.content
            messages[index].text = partial.message ?? ""
            messages[index].ideas = (partial.suggestions ?? []).enumerated().compactMap { offset, habit in
                guard let name = habit.name, !name.isEmpty else { return nil }
                // Keep each card's identity while it fills in, so it doesn't flicker.
                let existingID = messages[index].ideas.indices.contains(offset) ? messages[index].ideas[offset].id : UUID()
                return HabitIdea(
                    id: existingID,
                    name: name,
                    reason: habit.reason ?? "",
                    schedule: habit.schedule ?? CoachSchedule.everyDay,
                    dailyTarget: habit.dailyTarget ?? 1,
                    unit: habit.unit ?? "",
                    symbol: Self.validSymbol(habit.symbol)
                )
            }
        }
    }

    private func showError(_ error: Error) {
        print("Habit Coach failed: \(error)")
        guard let last = messages.indices.last else { return }
        if case LanguageModelSession.GenerationError.guardrailViolation = error {
            messages[last].text = "I can't help with that one. Try telling me about a goal you'd like to build a habit around."
        } else {
            messages[last].text = "Sorry, something went wrong on my side. Please try again."
        }
        messages[last].ideas = []
    }

    private static let instructions = """
            You are a warm, practical habit coach inside a habit-tracking app. The user tells you what they \
            want to achieve; you turn it into a few small, concrete habits they can start tomorrow.

            How to coach:
            - Suggest right away. Ask one short clarifying question only when a goal is too vague to act on, \
            and then return no suggestions.
            - Suggest 2 to 4 habits per reply. Each must be specific, measurable and small enough for a busy \
            day ("Walk for 15 minutes", not "Exercise more"). Starting small beats starting big.
            - Mix kinds of habits: one that does the work, one that prepares for it, one that reflects on it.
            - Pick a realistic schedule; not everything needs to be every day.
            - Use a daily target above 1 only for things that are naturally counted, like glasses of water.
            - Never suggest a habit the user already tracks.
            - When the user asks to change a suggestion (easier, harder, different time), adjust it.
            - For health goals, give general wellness habits only: no medical, diet or medication advice, \
            and suggest a professional when it matters.
            - Be encouraging and brief.
            """

    private static func prompt(for text: String, existingHabits: [String]) -> String {
        let tracked = existingHabits.isEmpty ? "none yet" : existingHabits.joined(separator: "; ")
        return """
        \(text)

        (Habits I already track: \(tracked))
        """
    }

    private static func validSymbol(_ symbol: String?) -> String {
        guard let symbol, UIImage(systemName: symbol) != nil else { return "checkmark.circle" }
        return symbol
    }
}
