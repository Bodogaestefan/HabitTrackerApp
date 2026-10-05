import Foundation

/// App-wide names and links, kept in one place for the App Store listing.
enum AppInfo {
    static let name = "HabitTracker"

    /// Apple's standard license agreement, which App Review accepts as the Terms of Use for subscriptions.
    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    // TODO: Replace with the hosted privacy policy before submitting to the App Store.
    static let privacyPolicyURL = URL(string: "https://example.com/habittracker/privacy")!

    /// How many habits the free version can track.
    static let freeHabitLimit = 4
}
