import StoreKit
import SwiftUI

/// The HabitTracker Pro offer: what Pro unlocks, the plans, and the legally required links.
struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @StateObject private var store = StoreService.shared

    @State private var selectedID = StoreService.ProductID.yearly
    @State private var trialEligible: Set<String> = []
    @State private var isPurchasing = false
    @State private var errorMessage: String?

    private var selected: Product? { store.products.first { $0.id == selectedID } }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                header

                VStack(spacing: 6) {
                    Text("\(AppInfo.name) Pro")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text("Build every habit you want, with a companion that grows with you.")
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal)

                VStack(alignment: .leading, spacing: 14) {
                    Benefit(icon: "infinity", title: "Unlimited habits", detail: "The free version tracks up to \(AppInfo.freeHabitLimit).")
                    Benefit(icon: "wand.and.stars", title: "Recreate your companion anytime", detail: "Design new companions and redraw their moods.")
                    Benefit(icon: "chart.bar.xaxis", title: "Full stats", detail: "Weekly charts and 30-day completion for every habit.")
                    Benefit(icon: "heart.fill", title: "Support future updates", detail: "Made by an independent developer.")
                }
                .padding(.horizontal, 24)

                plans

                purchaseButton

                footer
            }
            .padding(.bottom, 24)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .overlay(alignment: .topTrailing) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 32)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .accessibilityLabel("Close")
            .padding(16)
        }
        .task {
            if store.products.isEmpty {
                await store.loadProducts()
            }
            for product in store.products {
                if await product.subscription?.isEligibleForIntroOffer == true, product.subscription?.introductoryOffer != nil {
                    trialEligible.insert(product.id)
                }
            }
        }
        .onChange(of: store.isPro) { _, isPro in
            if isPro { dismiss() }
        }
        .alert("Purchase failed", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: - Sections

    private var header: some View {
        ZStack {
            MoodSceneView(mood: .energetic)
            if let companion = CompanionStore.image(for: .energetic) {
                LivingCompanionImage(image: companion, mood: .energetic, isCutout: CompanionStore.isCutout, size: CGSize(width: 170, height: 160))
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 14)
            } else {
                Image(systemName: "sparkles")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(Theme.accentGradient)
                    .frame(width: 96, height: 96)
                    .background(.ultraThinMaterial, in: Circle())
            }
        }
        .frame(height: 230)
        .ignoresSafeArea(edges: .top)
    }

    @ViewBuilder
    private var plans: some View {
        if store.products.isEmpty {
            VStack(spacing: 10) {
                if store.isLoadingProducts {
                    ProgressView()
                } else {
                    Text("Couldn't reach the App Store.")
                        .foregroundStyle(.secondary)
                    Button("Try Again") {
                        Task { await store.loadProducts() }
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 120)
        } else {
            VStack(spacing: 10) {
                ForEach(store.products) { product in
                    PlanCard(
                        product: product,
                        isSelected: product.id == selectedID,
                        hasTrial: trialEligible.contains(product.id)
                    )
                    .onTapGesture { selectedID = product.id }
                }
            }
            .padding(.horizontal)
        }
    }

    private var purchaseButton: some View {
        Button {
            guard let selected else { return }
            Task { await buy(selected) }
        } label: {
            Group {
                if isPurchasing {
                    ProgressView().tint(.white)
                } else {
                    Text(callToAction)
                }
            }
            .font(.system(.headline, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Theme.accentGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(selected == nil || isPurchasing)
        .opacity(selected == nil ? 0.5 : 1)
        .padding(.horizontal)
    }

    private var callToAction: String {
        guard let selected else { return "Continue" }
        if trialEligible.contains(selected.id), let trial = selected.subscription?.introductoryOffer?.period {
            return "Start \(trial.trialDescription) free trial"
        }
        return selected.type == .nonConsumable ? "Unlock Pro forever" : "Subscribe"
    }

    private var footer: some View {
        VStack(spacing: 10) {
            if let selected, selected.type == .autoRenewable {
                Text(renewalTerms(for: selected))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            HStack(spacing: 18) {
                Button("Restore Purchases") {
                    Task { await store.restorePurchases() }
                }
                Button("Terms") { openURL(AppInfo.termsURL) }
                Button("Privacy") { openURL(AppInfo.privacyPolicyURL) }
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
    }

    private func renewalTerms(for product: Product) -> String {
        let period = product.subscription.map { $0.subscriptionPeriod.unit == .year ? "year" : "month" } ?? "period"
        let trial = trialEligible.contains(product.id) ? "After the free trial, " : ""
        return "\(trial)\(product.displayPrice) per \(period). Renews automatically unless cancelled at least 24 hours before the end of the period. Manage or cancel anytime in Settings."
    }

    private func buy(_ product: Product) async {
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            if try await store.purchase(product) {
                dismiss()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct Benefit: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 36, height: 36)
                .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                Text(detail)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct PlanCard: View {
    let product: Product
    let isSelected: Bool
    let hasTrial: Bool

    private var title: String {
        switch product.id {
        case StoreService.ProductID.yearly: return "Yearly"
        case StoreService.ProductID.monthly: return "Monthly"
        default: return "Lifetime"
        }
    }

    private var subtitle: String {
        switch product.id {
        case StoreService.ProductID.yearly:
            let monthly = (product.price / 12).formatted(product.priceFormatStyle)
            return hasTrial ? "Free for 7 days, then \(product.displayPrice)/year (\(monthly)/mo)" : "\(product.displayPrice)/year (\(monthly)/mo)"
        case StoreService.ProductID.monthly:
            return "\(product.displayPrice)/month"
        default:
            return "\(product.displayPrice) once, yours forever"
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(isSelected ? Theme.accent : Color.secondary.opacity(0.5))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.system(.headline, design: .rounded))
                    if product.id == StoreService.ProductID.yearly {
                        Text("BEST VALUE")
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Theme.accent, in: Capsule())
                    }
                }
                Text(subtitle)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isSelected ? Theme.accent : Color.clear, lineWidth: 2)
        )
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

private extension Product.SubscriptionPeriod {
    /// "7-day", "1-month" and so on.
    var trialDescription: String {
        switch unit {
        case .day: return "\(value)-day"
        case .week: return "\(value * 7)-day"
        case .month: return "\(value)-month"
        case .year: return "\(value)-year"
        @unknown default: return ""
        }
    }
}
