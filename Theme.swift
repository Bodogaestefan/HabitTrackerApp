import SwiftUI

enum Theme {
    static let mint = Color(red: 0.20, green: 0.78, blue: 0.60)
    static let mintDeep = Color(red: 0.09, green: 0.55, blue: 0.42)
    static let coral = Color(red: 0.98, green: 0.42, blue: 0.42)
    static let amber = Color(red: 0.95, green: 0.68, blue: 0.24)

    static let cardBackground = Color(uiColor: .secondarySystemGroupedBackground)

    static var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [mint.opacity(0.15), Color(uiColor: .systemBackground)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static func streakGradient(for streak: Int) -> LinearGradient {
        let colors: [Color] = streak == 0 ? [.gray.opacity(0.3), .gray.opacity(0.15)] : [mint, mintDeep]
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

extension View {
    func cardStyle() -> some View {
        self
            .background(Theme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: .black.opacity(0.06), radius: 12, x: 0, y: 4)
    }
}
