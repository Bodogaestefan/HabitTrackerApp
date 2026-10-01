import SwiftUI

enum CompanionColorScheme: String, CaseIterable, Identifiable {
    case classic, ocean, sunset, berry, forest, galaxy

    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }

    private var baseColors: [Color] {
        switch self {
        case .classic: return [Theme.mint, Theme.mintDeep]
        case .ocean: return [Color(red: 0.25, green: 0.55, blue: 0.95), Color(red: 0.05, green: 0.25, blue: 0.55)]
        case .sunset: return [Color(red: 0.98, green: 0.55, blue: 0.25), Color(red: 0.85, green: 0.2, blue: 0.4)]
        case .berry: return [Color(red: 0.75, green: 0.25, blue: 0.65), Color(red: 0.4, green: 0.1, blue: 0.45)]
        case .forest: return [Color(red: 0.4, green: 0.65, blue: 0.3), Color(red: 0.15, green: 0.35, blue: 0.15)]
        case .galaxy: return [Color(red: 0.5, green: 0.3, blue: 0.9), Color(red: 0.15, green: 0.1, blue: 0.45)]
        }
    }

    func gradient(for mood: CompanionMood) -> LinearGradient {
        switch mood {
        case .energetic:
            return LinearGradient(colors: baseColors + [.white.opacity(0.35)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .content:
            return LinearGradient(colors: baseColors, startPoint: .topLeading, endPoint: .bottomTrailing)
        case .lazy:
            return LinearGradient(colors: baseColors.map { $0.opacity(0.5) }, startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    var swatch: LinearGradient {
        LinearGradient(colors: baseColors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}
