import SwiftUI

enum CompanionColorScheme: String, CaseIterable, Identifiable {
    case classic, sunset, ocean, forest, berry, galaxy, molten, glacier, golden, prismatic

    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }

    var tier: Int {
        switch self {
        case .classic: return 1
        case .sunset: return 2
        case .ocean: return 3
        case .forest: return 4
        case .berry: return 5
        case .galaxy: return 6
        case .molten: return 7
        case .glacier: return 8
        case .golden: return 9
        case .prismatic: return 10
        }
    }

    var unlockThreshold: Int {
        switch self {
        case .classic: return 0
        case .sunset: return 5
        case .ocean: return 15
        case .forest: return 30
        case .berry: return 50
        case .galaxy: return 75
        case .molten: return 110
        case .glacier: return 150
        case .golden: return 200
        case .prismatic: return 300
        }
    }

    private var baseColors: [Color] {
        switch self {
        case .classic: return [Theme.mint, Theme.mintDeep]
        case .sunset: return [Theme.amber, Color(red: 0.85, green: 0.3, blue: 0.3)]
        case .ocean: return [Color(red: 0.25, green: 0.55, blue: 0.95), Color(red: 0.05, green: 0.25, blue: 0.55)]
        case .forest: return [Color(red: 0.4, green: 0.65, blue: 0.3), Color(red: 0.15, green: 0.35, blue: 0.15)]
        case .berry: return [Color(red: 0.75, green: 0.25, blue: 0.65), Color(red: 0.4, green: 0.1, blue: 0.45)]
        case .galaxy: return [Color(red: 0.5, green: 0.3, blue: 0.9), Color(red: 0.15, green: 0.1, blue: 0.45)]
        case .molten: return [Color(red: 1.0, green: 0.55, blue: 0.1), Color(red: 0.6, green: 0.05, blue: 0.05)]
        case .glacier: return [Color(red: 0.7, green: 0.9, blue: 1.0), Color(red: 0.25, green: 0.5, blue: 0.7)]
        case .golden: return [Color(red: 1.0, green: 0.85, blue: 0.4), Color(red: 0.75, green: 0.55, blue: 0.1)]
        case .prismatic: return [Color(red: 0.9, green: 0.3, blue: 0.9), Color(red: 0.3, green: 0.6, blue: 1.0)]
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

    var hasEmberFlourish: Bool { self == .molten }
    var hasFrostFlourish: Bool { self == .glacier }
    var hasShimmerFlourish: Bool { self == .golden }
    var hasHolographicFlourish: Bool { self == .prismatic }
}
