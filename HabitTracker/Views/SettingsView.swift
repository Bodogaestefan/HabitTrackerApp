import SwiftUI
import SwiftData
import StoreKit
import UserNotifications
import UniformTypeIdentifiers
import ImagePlayground

/// App settings: look and feel, the companion, reminders, Pro, your data, and the legal bits.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview
    @Environment(\.supportsImagePlayground) private var supportsImagePlayground
    @Query(sort: \Habit.createdAt) private var habits: [Habit]
    @StateObject private var store = StoreService.shared

    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var showingPaywall = false
    @State private var showingCollection = false
    @State private var managingSubscription = false
    @State private var confirmingDelete = false

    var body: some View {
        @Bindable var settings = AppSettings.shared

        NavigationStack {
            Form {
                appearanceSection(settings: settings)
                companionSection(settings: settings)
                if Self.hasCloudModel {
                    intelligenceSection(settings: settings)
                }
                remindersSection
                proSection
                dataSection
                aboutSection
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { await refreshNotificationStatus() }
            .onChange(of: settings.accent) { WidgetRefresher.reloadAll() }
            .onChange(of: settings.showsCompanion) { WidgetRefresher.reloadAll() }
            .sheet(isPresented: $showingPaywall) { PaywallView() }
            .sheet(isPresented: $showingCollection) { CompanionCollectionView() }
            .manageSubscriptionsSheet(isPresented: $managingSubscription)
            .confirmationDialog("Delete all habits?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete All Habits", role: .destructive, action: deleteAllHabits)
            } message: {
                Text("Every habit and its history will be deleted from this iPhone. This can't be undone.")
            }
        }
    }

    // MARK: - Sections

    private func appearanceSection(settings: AppSettings) -> some View {
        @Bindable var settings = settings
        return Section {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Accent Color")
                    Spacer()
                    Text(settings.accent.title)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 0) {
                    ForEach(AppAccent.allCases) { accent in
                        let isSelected = settings.accent == accent
                        Button {
                            withAnimation(.snappy) { settings.accent = accent }
                        } label: {
                            Circle()
                                .fill(accent.color)
                                .frame(width: 34, height: 34)
                                .overlay {
                                    if isSelected {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundStyle(.white)
                                    }
                                }
                                .overlay(
                                    Circle()
                                        .stroke(accent.color.opacity(isSelected ? 0.45 : 0), lineWidth: 3)
                                        .padding(-5)
                                )
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(accent.title)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .padding(.vertical, 6)
                .sensoryFeedback(.selection, trigger: settings.accent)
            }

            Picker("Appearance", selection: $settings.appearance) {
                ForEach(AppAppearanceMode.allCases) { Text($0.title).tag($0) }
            }
        } header: {
            Text("Appearance")
        }
    }

    private func companionSection(settings: AppSettings) -> some View {
        @Bindable var settings = settings
        return Section {
            Toggle("Show on Home", isOn: $settings.showsCompanion)
            Button {
                showingCollection = true
            } label: {
                LabeledContent("Collection") {
                    Text("\(CompanionCollection.shared.companions.count)")
                }
            }
            .foregroundStyle(.primary)

            if supportsImagePlayground {
                Picker("Drawing Style", selection: $settings.imageStyle) {
                    ForEach(CompanionImageStyle.allCases) { Text($0.title).tag($0) }
                }
                // Only background drawing is checked; on iOS 27 every pose is approved in Image Playground.
                if Self.drawsInBackground && settings.imageStyle != .chatGPT {
                    Toggle("Check Every Mood", isOn: $settings.checksPoses)
                }
            }
        } header: {
            Text("Companion")
        } footer: {
            if supportsImagePlayground {
                Text(companionFooter(for: settings.imageStyle))
            } else {
                Text("Designing your own companions needs an iPhone with Apple Intelligence.")
            }
        }
    }

    private static var drawsInBackground: Bool {
        if #available(iOS 27.0, *) { return false }
        return true
    }

    private func companionFooter(for style: CompanionImageStyle) -> String {
        let check = "Check Every Mood has Apple Intelligence look at each new drawing and redraw it if the mood doesn't come through (iOS 27). It's slower but more reliable."
        switch style {
        case .animation, .illustration:
            if #available(iOS 27.0, *) {
                return "\(style.title) is drawn by Image Playground with Apple's Private Cloud Compute. You'll create each mood in Image Playground, one after another."
            }
            return "\(style.title) is drawn on your iPhone by Image Playground. \(check)"
        case .chatGPT:
            return "ChatGPT draws more detailed companions in Image Playground: you'll create each mood there, one after another. Your description and drawings are sent to OpenAI. It needs the ChatGPT extension in Settings > Apple Intelligence & Siri."
        }
    }

    private static var hasCloudModel: Bool {
        guard AppInfo.hasPrivateCloudComputeEntitlement else { return false }
        if #available(iOS 27.0, *) { return true }
        return false
    }

    private func intelligenceSection(settings: AppSettings) -> some View {
        @Bindable var settings = settings
        return Section {
            Toggle("Use Private Cloud Compute", isOn: $settings.usesCloudModel)
        } header: {
            Text("Apple Intelligence")
        } footer: {
            Text("Designing companions, checking their moods and the Habit Coach use Apple's larger model on Private Cloud Compute when it's available, for more accurate results. Your data is never stored or seen by Apple. Turn this off to keep everything on your iPhone; the smaller on-device model is used instead, and always when you're offline.")
        }
    }

    private var remindersSection: some View {
        Section {
            LabeledContent("Notifications") {
                Text(notificationStatusText)
            }
            if notificationStatus == .denied {
                Button("Turn On in Settings") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        openURL(url)
                    }
                }
            } else if notificationStatus == .notDetermined {
                Button("Allow Reminders") {
                    Task {
                        await NotificationManager.requestAuthorization()
                        await refreshNotificationStatus()
                    }
                }
            }
        } header: {
            Text("Reminders")
        } footer: {
            Text("Set a reminder time for each habit when you add or edit it. Reminders only arrive on the days a habit is planned.")
        }
    }

    private var proSection: some View {
        Section {
            if store.isPro {
                Label("\(AppInfo.name) Pro is active", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(Theme.accentText)
                Button("Manage Subscription") { managingSubscription = true }
            } else {
                Button {
                    showingPaywall = true
                } label: {
                    Label("Upgrade to Pro", systemImage: "crown.fill")
                }
            }
            Button("Restore Purchases") {
                Task { await store.restorePurchases() }
            }
        } header: {
            Text("Pro")
        }
    }

    private var dataSection: some View {
        Section {
            ShareLink(item: HabitsCSV(text: Self.csv(for: habits)), preview: SharePreview("Habits.csv")) {
                Label("Export Habits as CSV", systemImage: "square.and.arrow.up")
            }
            .disabled(habits.isEmpty)

            Button(role: .destructive) {
                confirmingDelete = true
            } label: {
                Label("Delete All Habits", systemImage: "trash")
            }
            .disabled(habits.isEmpty)
        } header: {
            Text("Your Data")
        } footer: {
            Text("Everything stays on your iPhone. Nothing is collected or sent anywhere.")
        }
    }

    private var aboutSection: some View {
        Section {
            Button("Rate \(AppInfo.name)") { requestReview() }
            Link("Privacy Policy", destination: AppInfo.privacyPolicyURL)
            Link("Terms of Use", destination: AppInfo.termsURL)
            LabeledContent("Version", value: Self.version)
        } header: {
            Text("About")
        }
    }

    // MARK: - Actions

    private var notificationStatusText: String {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral: return "On"
        case .denied: return "Off"
        default: return "Not set up"
        }
    }

    private func refreshNotificationStatus() async {
        notificationStatus = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    private func deleteAllHabits() {
        for habit in habits {
            NotificationManager.cancel(for: habit)
            modelContext.delete(habit)
        }
        WidgetRefresher.reloadAll(after: modelContext)
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    /// One row per habit per day with any logs.
    private static func csv(for habits: [Habit]) -> String {
        let calendar = Calendar.current
        let dateFormat = Date.ISO8601FormatStyle().year().month().day()
        var rows = ["Habit,Date,Count,Target,Unit,Completed"]
        for habit in habits {
            let byDay = Dictionary(grouping: habit.logs) { calendar.startOfDay(for: $0.completedOn) }
            for day in byDay.keys.sorted() {
                let count = byDay[day]?.count ?? 0
                let target = max(habit.targetCount, 1)
                rows.append([escape(habit.name), day.formatted(dateFormat), "\(count)", "\(target)", escape(habit.countUnit ?? ""), count >= target ? "yes" : "no"].joined(separator: ","))
            }
        }
        return rows.joined(separator: "\n")
    }

    private static func escape(_ field: String) -> String {
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}

/// The exported habit history, shared as a CSV file.
private struct HabitsCSV: Transferable {
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { export in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("Habits.csv")
            try export.text.write(to: url, atomically: true, encoding: .utf8)
            return SentTransferredFile(url)
        }
    }
}
