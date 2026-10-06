import Foundation

/// App-wide names and links, kept in one place for the App Store listing.
enum AppInfo {
    static let name = "HabitTracker"

    /// Apple's standard license agreement, which App Review accepts as the Terms of Use for subscriptions.
    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    // TODO: Replace with the hosted privacy policy before submitting to the App Store.
    static let privacyPolicyURL = URL(string: "https://example.com/habittracker/privacy")!

    /// Whether the app has Apple's managed `com.apple.developer.private-cloud-compute` entitlement.
    /// Creating the Private Cloud Compute model without it stops the app, so it stays off until Apple grants
    /// the entitlement: request it at https://developer.apple.com/contact/request/private-cloud-compute/,
    /// add it to HabitTracker.entitlements, then set this to true.
    static let hasPrivateCloudComputeEntitlement = false

    /// How many habits the free version can track.
    static let freeHabitLimit = 4
}
