import SwiftUI
import SwiftData

struct AddHabitView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var habitToEdit: Habit? = nil

    @State private var name: String = ""
    @State private var description: String = ""
    @State private var reminderEnabled = false
    @State private var reminderTime = Date()

    private enum FrequencyMode: String, CaseIterable { case everyDay = "Every day", specificDays = "Specific days" }
    @State private var frequencyMode: FrequencyMode = .everyDay
    @State private var selectedWeekdays: Set<Int> = []
    private let weekdaySymbols = Calendar.current.shortWeekdaySymbols

    @State private var habitType: HabitType = .binary
    @State private var targetCount: Int = 5
    @State private var countUnit: String = ""

    private var isEditing: Bool { habitToEdit != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section("Habit") {
                    TextField("Name", text: $name)
                    TextField("Description (optional)", text: $description, axis: .vertical)
                        .lineLimit(2...4)

                    Toggle("Daily reminder", isOn: $reminderEnabled.animation())
                    if reminderEnabled {
                        DatePicker("Time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                    }

                    Picker("Frequency", selection: $frequencyMode) {
                        ForEach(FrequencyMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if frequencyMode == .specificDays {
                        HStack {
                            ForEach(0..<7, id: \.self) { i in
                                let weekday = i + 1
                                Button {
                                    if selectedWeekdays.contains(weekday) {
                                        selectedWeekdays.remove(weekday)
                                    } else {
                                        selectedWeekdays.insert(weekday)
                                    }
                                } label: {
                                    Text(weekdaySymbols[i].prefix(1))
                                        .font(.footnote.bold())
                                        .frame(width: 32, height: 32)
                                        .background(selectedWeekdays.contains(weekday) ? Theme.accent : Color.gray.opacity(0.15))
                                        .foregroundStyle(selectedWeekdays.contains(weekday) ? .white : .primary)
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Picker("Type", selection: $habitType) {
                        ForEach(HabitType.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if habitType == .counter {
                        Stepper("Target: \(targetCount) per day", value: $targetCount, in: 2...20)
                        TextField("Unit (optional, e.g. glasses)", text: $countUnit)
                    }
                }
            }
            .navigationTitle(isEditing ? "Edit Habit" : "New Habit")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isEditing ? "Save" : "Add") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let habit = habitToEdit {
                    name = habit.name
                    description = habit.habitDescription ?? ""
                    if let existingReminder = habit.reminderTime {
                        reminderEnabled = true
                        reminderTime = existingReminder
                    }
                    if !habit.scheduledWeekdays.isEmpty {
                        frequencyMode = .specificDays
                        selectedWeekdays = Set(habit.scheduledWeekdays)
                    }
                    habitType = habit.habitType
                    targetCount = habit.targetCount
                    countUnit = habit.countUnit ?? ""
                }
            }
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let trimmedDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalDescription = trimmedDescription.isEmpty ? nil : trimmedDescription
        let finalReminderTime = reminderEnabled ? reminderTime : nil
        let finalWeekdays: [Int] = frequencyMode == .everyDay ? [] : Array(selectedWeekdays)
        let finalUnit = countUnit.trimmingCharacters(in: .whitespaces)
        let finalCountUnit = finalUnit.isEmpty ? nil : finalUnit
        let finalTargetCount = habitType == .counter ? targetCount : 1

        let habit: Habit
        if let existing = habitToEdit {
            existing.name = trimmedName
            existing.habitDescription = finalDescription
            existing.reminderTime = finalReminderTime
            existing.scheduledWeekdays = finalWeekdays
            existing.habitType = habitType
            existing.targetCount = finalTargetCount
            existing.countUnit = finalCountUnit
            habit = existing
        } else {
            habit = Habit(
                name: trimmedName,
                habitDescription: finalDescription,
                reminderTime: finalReminderTime,
                scheduledWeekdays: finalWeekdays,
                habitType: habitType,
                targetCount: finalTargetCount,
                countUnit: finalCountUnit
            )
            modelContext.insert(habit)
        }

        WidgetRefresher.reloadAll(after: modelContext)
        if reminderEnabled {
            // Ask at the moment it's needed, so the request makes sense to the user.
            Task {
                await NotificationManager.requestAuthorization()
                NotificationManager.schedule(for: habit)
            }
        } else {
            NotificationManager.schedule(for: habit)
        }
        dismiss()
    }
}
