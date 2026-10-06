import Foundation
import FoundationModels

/// Chooses the language model behind the app's Apple Intelligence features. On iOS 27 it prefers Apple's
/// larger model on Private Cloud Compute (when allowed in Settings, available and within its quota) and
/// falls back to the on-device model, so features keep working offline or once the quota runs out.
@MainActor
enum IntelligenceModel {
    enum Need {
        /// Text in, text or structured output out.
        case text
        /// Also reads images.
        case vision
    }

    enum Failure: LocalizedError {
        case unavailable

        var errorDescription: String? { "Apple Intelligence isn't available right now." }
    }

    /// Whether any model can handle `need` right now.
    static func isAvailable(for need: Need = .text) -> Bool {
        cloudIsUsable(for: need) || localIsUsable(for: need)
    }

    /// Whether the larger Private Cloud Compute model will be used.
    static var usesCloud: Bool { cloudIsUsable(for: .text) }

    /// A session with the best model available, for conversations that keep their own session.
    static func makeSession(instructions: String, need: Need = .text) -> LanguageModelSession? {
        sessions(instructions: instructions, need: need).first
    }

    /// An on-device session, used when a cloud conversation fails partway.
    static func makeLocalSession(instructions: String) -> LanguageModelSession? {
        localIsUsable(for: .text) ? LanguageModelSession(model: SystemLanguageModel.default, instructions: instructions) : nil
    }

    /// Runs `body` with the best model, trying the next one if it fails for a reason the next model might
    /// not share (network, quota, a missing capability). Content refusals are passed straight through.
    static func run<Result>(instructions: String, need: Need = .text,
                            _ body: (LanguageModelSession) async throws -> Result) async throws -> Result {
        let candidates = sessions(instructions: instructions, need: need)
        guard !candidates.isEmpty else { throw Failure.unavailable }
        var lastError: Error = Failure.unavailable
        for (index, session) in candidates.enumerated() {
            do {
                return try await body(session)
            } catch {
                lastError = error
                let isLast = index == candidates.count - 1
                if isLast || !shouldFallBack(after: error) { throw error }
                print("Model attempt \(index + 1) failed, falling back: \(error)")
            }
        }
        throw lastError
    }

    static func shouldFallBack(after error: Error) -> Bool {
        if error is CancellationError { return false }
        if let error = error as? LanguageModelSession.GenerationError {
            switch error {
            case .guardrailViolation, .refusal: return false
            default: return true
            }
        }
        return true
    }

    // MARK: - Choosing

    private static func sessions(instructions: String, need: Need) -> [LanguageModelSession] {
        var sessions: [LanguageModelSession] = []
        if #available(iOS 27.0, *), cloudIsUsable(for: need) {
            sessions.append(LanguageModelSession(model: PrivateCloudComputeLanguageModel(), instructions: instructions))
        }
        if localIsUsable(for: need) {
            sessions.append(LanguageModelSession(model: SystemLanguageModel.default, instructions: instructions))
        }
        return sessions
    }

    private static func cloudIsUsable(for need: Need) -> Bool {
        // Touching the cloud model without the entitlement is a fatal error, so check that first.
        guard AppInfo.hasPrivateCloudComputeEntitlement,
              #available(iOS 27.0, *), AppSettings.shared.usesCloudModel else { return false }
        let model = PrivateCloudComputeLanguageModel()
        guard model.isAvailable, !model.quotaUsage.isLimitReached else { return false }
        return need == .text || model.capabilities.contains(.vision)
    }

    private static func localIsUsable(for need: Need) -> Bool {
        let model = SystemLanguageModel.default
        guard model.isAvailable else { return false }
        if need == .text { return true }
        if #available(iOS 27.0, *) { return model.capabilities.contains(.vision) }
        return false
    }
}
