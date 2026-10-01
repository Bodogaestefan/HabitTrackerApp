import SwiftUI

struct CompanionBadgeView: View {
    let species: CompanionSpecies
    let mood: CompanionMood
    var name: String = ""
    var colorScheme: CompanionColorScheme = .classic
    var size: CGFloat = 44

    private var displayLabel: String {
        name.trimmingCharacters(in: .whitespaces).isEmpty ? species.displayName : name
    }

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(colorScheme.gradient(for: mood))
                    .opacity(0.18)
                    .frame(width: size * 1.6, height: size * 1.6)

                Image(systemName: species.symbolName)
                    .font(.system(size: size))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(colorScheme.gradient(for: mood))
                    .opacity(mood == .lazy ? 0.75 : 1.0)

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
