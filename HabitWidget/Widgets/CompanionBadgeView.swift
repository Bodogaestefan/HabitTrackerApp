import SwiftUI
import UIKit

/// The companion's current mood pose for the widget, or a prompt to create one in the app.
struct CompanionBadgeView: View {
    let mood: CompanionMood
    let name: String?
    var size: CGFloat = 44

    private var artwork: UIImage? {
        // Three pixels per point covers every device scale.
        CompanionStore.thumbnail(for: mood, maxPixelSize: Int(size * 3))
    }

    var body: some View {
        if let name, let artwork {
            VStack(spacing: 4) {
                if CompanionStore.isCutout {
                    Image(uiImage: artwork)
                        .resizable()
                        .scaledToFit()
                        .frame(width: size, height: size)
                        .shadow(color: .black.opacity(0.2), radius: 4, y: 3)
                } else {
                    Image(uiImage: artwork)
                        .resizable()
                        .scaledToFill()
                        .frame(width: size, height: size)
                        .clipShape(RoundedRectangle(cornerRadius: size * 0.25, style: .continuous))
                }

                Text(name)
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(mood.textOnSky)
                    .lineLimit(1)
                Text(mood.title)
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(mood.textOnSky.opacity(0.75))
            }
        } else {
            VStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(mood.textOnSky)
                Text("Create your companion in the app")
                    .font(.system(.caption, design: .rounded, weight: .medium))
                    .foregroundStyle(mood.textOnSky)
                    .multilineTextAlignment(.center)
            }
        }
    }
}
