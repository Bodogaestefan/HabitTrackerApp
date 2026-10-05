import SwiftUI
import UIKit

struct CompanionBadgeView: View {
    let species: CompanionSpecies
    let mood: CompanionMood
    var name: String = ""
    var colorScheme: CompanionColorScheme = .classic
    var size: CGFloat = 44

    private var displayLabel: String {
        name.trimmingCharacters(in: .whitespaces).isEmpty ? species.displayName : name
    }

    private var customImage: UIImage? {
        guard species == .custom else { return nil }
        // Three pixels per point covers every device scale.
        return CustomAvatarStore.loadAvatarThumbnail(for: mood, maxPixelSize: Int(size * 3))
    }

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(colorScheme.gradient(for: mood))
                    .opacity(0.18)
                    .frame(width: size * 1.0, height: size * 1.0)

                if let avatar = customImage, CustomAvatarStore.isCutout {
                    Image(uiImage: avatar)
                        .resizable()
                        .scaledToFit()
                        .frame(width: size, height: size)
                        .shadow(color: .black.opacity(0.2), radius: 4, y: 3)
                } else if let avatar = customImage {
                    Image(uiImage: avatar)
                        .resizable()
                        .scaledToFill()
                        .frame(width: size, height: size)
                        .clipShape(RoundedRectangle(cornerRadius: size * 0.25, style: .continuous))
                        .opacity(mood == .lazy ? 0.75 : 1.0)
                } else {
                    Image(systemName: species.symbolName)
                        .font(.system(size: size))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(colorScheme.gradient(for: mood))
                        .opacity(mood == .lazy ? 0.75 : 1.0)
                }

                if mood == .lazy {
                    Text("💤")
                        .font(.system(size: size * 0.3))
                        .offset(x: size * 0.45, y: -size * 0.45)
                }
            }

            Text(displayLabel)
                .font(.system(.caption2, design: .rounded, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}
