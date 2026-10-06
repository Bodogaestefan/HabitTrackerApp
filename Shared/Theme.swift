import Observation
import SwiftUI
import UIKit

/// The accent colors the user can choose in Settings. One accent drives every button, selection,
/// progress ring and "done" state, so the whole app stays one consistent color.
enum AppAccent: String, CaseIterable, Identifiable {
    case mint, forest, ocean, sunset, rose, graphite

    var id: String { rawValue }

    var title: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .mint: return Color(red: 0.13, green: 0.66, blue: 0.50)
        case .forest: return Color(red: 0.22, green: 0.52, blue: 0.33)
        case .ocean: return Color(red: 0.13, green: 0.48, blue: 0.82)
        case .sunset: return Color(red: 0.91, green: 0.44, blue: 0.18)
        case .rose: return Color(red: 0.86, green: 0.30, blue: 0.43)
        case .graphite:
            // A little lighter in dark mode so it still stands out from the background.
            return Color(uiColor: UIColor { traits in
                traits.userInterfaceStyle == .dark
                    ? UIColor(red: 0.56, green: 0.59, blue: 0.64, alpha: 1)
                    : UIColor(red: 0.26, green: 0.29, blue: 0.34, alpha: 1)
            })
        }
    }
}

/// Light, dark, or follow the system.
enum AppAppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// How companion artwork is drawn.
enum CompanionImageStyle: String, CaseIterable, Identifiable {
    case animation, illustration, chatGPT

    var id: String { rawValue }

    var title: String {
        switch self {
        case .animation: return "Animation"
        case .illustration: return "Illustration"
        case .chatGPT: return "ChatGPT"
        }
    }
}

/// The user's preferences, stored in the app group so the widgets follow them too. Views that read a
/// setting update automatically when it changes.
@Observable
final class AppSettings {
    static let shared = AppSettings()

    private enum Key {
        static let accent = "appAccent"
        static let appearance = "appAppearance"
        static let imageStyle = "companionImageStyle"
        static let checksPoses = "companionChecksPoses"
        static let showsCompanion = "homeShowsCompanion"
        static let usesCloudModel = "usesCloudModel"
    }

    private var storedAccent: AppAccent = .mint
    private var storedAppearance: AppAppearanceMode = .system
    private var storedImageStyle: CompanionImageStyle = .animation
    private var storedChecksPoses = true
    private var storedShowsCompanion = true
    private var storedUsesCloudModel = true

    private var defaults: UserDefaults? { UserDefaults(suiteName: SharedModelContainer.appGroupID) }

    private init() {
        reload()
    }

    var accent: AppAccent {
        get { storedAccent }
        set { storedAccent = newValue; defaults?.set(newValue.rawValue, forKey: Key.accent) }
    }

    var appearance: AppAppearanceMode {
        get { storedAppearance }
        set { storedAppearance = newValue; defaults?.set(newValue.rawValue, forKey: Key.appearance) }
    }

    var imageStyle: CompanionImageStyle {
        get { storedImageStyle }
        set { storedImageStyle = newValue; defaults?.set(newValue.rawValue, forKey: Key.imageStyle) }
    }

    /// Whether each companion pose is checked by Apple Intelligence and redrawn if the mood doesn't read.
    var checksPoses: Bool {
        get { storedChecksPoses }
        set { storedChecksPoses = newValue; defaults?.set(newValue, forKey: Key.checksPoses) }
    }

    var showsCompanion: Bool {
        get { storedShowsCompanion }
        set { storedShowsCompanion = newValue; defaults?.set(newValue, forKey: Key.showsCompanion) }
    }

    /// Whether Apple Intelligence features may use Apple's larger model on Private Cloud Compute (iOS 27).
    var usesCloudModel: Bool {
        get { storedUsesCloudModel }
        set { storedUsesCloudModel = newValue; defaults?.set(newValue, forKey: Key.usesCloudModel) }
    }

    /// Re-reads the stored settings. Widgets call this because the app may have changed them.
    func reload() {
        storedAccent = defaults?.string(forKey: Key.accent).flatMap(AppAccent.init(rawValue:)) ?? .mint
        storedAppearance = defaults?.string(forKey: Key.appearance).flatMap(AppAppearanceMode.init(rawValue:)) ?? .system
        storedImageStyle = defaults?.string(forKey: Key.imageStyle).flatMap(CompanionImageStyle.init(rawValue:)) ?? .animation
        storedChecksPoses = defaults?.object(forKey: Key.checksPoses) as? Bool ?? true
        storedShowsCompanion = defaults?.object(forKey: Key.showsCompanion) as? Bool ?? true
        storedUsesCloudModel = defaults?.object(forKey: Key.usesCloudModel) as? Bool ?? true
    }
}

/// The app's colors. Everything interactive uses `accent`; the rest have one fixed meaning each.
enum Theme {
    /// The user's accent: buttons, selection, progress, and anything done.
    static var accent: Color { AppSettings.shared.accent.color }

    /// The accent adjusted for text and icons on a pale accent background: darker in light mode,
    /// lighter in dark mode.
    static var accentText: Color {
        let accent = UIColor(accent)
        return Color(uiColor: UIColor { traits in
            let dark = traits.userInterfaceStyle == .dark
            return Self.mix(accent.resolvedColor(with: traits), with: dark ? .white : .black, by: dark ? 0.3 : 0.25)
        })
    }

    /// Somewhere in between: an okay week, a reminder.
    static let caution = Color(red: 0.93, green: 0.62, blue: 0.18)
    /// Missed days and things going down.
    static let negative = Color(red: 0.89, green: 0.36, blue: 0.36)
    /// Streaks.
    static let streak = Color(red: 0.96, green: 0.52, blue: 0.16)

    static let background = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)

    private static func mix(_ color: UIColor, with other: UIColor, by amount: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        color.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        other.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(red: r1 + (r2 - r1) * amount, green: g1 + (g2 - g1) * amount, blue: b1 + (b2 - b1) * amount, alpha: a1)
    }
}

extension View {
    /// The standard card: grouped background, rounded corners, a soft shadow in light mode.
    func cardStyle() -> some View {
        modifier(CardStyle())
    }
}

private struct CardStyle: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.06), radius: 12, x: 0, y: 4)
    }
}

/// The one primary action style: a full-width, solid accent button.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PrimaryButton(configuration: configuration)
    }

    private struct PrimaryButton: View {
        let configuration: Configuration
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.45)
                .scaleEffect(configuration.isPressed ? 0.98 : 1)
                .animation(.snappy(duration: 0.15), value: configuration.isPressed)
        }
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}
