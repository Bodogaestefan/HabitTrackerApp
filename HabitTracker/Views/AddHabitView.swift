import SwiftUI
import SwiftData
import WidgetKit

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

    private var isEditing: Bool { habitToEdit != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section("Habit") {
                    TextField("Name", text: $name)
                    TextField("Description (optional)", text: $description, axis: .vertical)
                        .lineLimit(2...4)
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
                                        .background(selectedWeekdays.contains(weekday) ? Theme.mint : Color.gray.opacity(0.15))
                                        .foregroundStyle(selectedWeekdays.contains(weekday) ? .white : .primary)
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    Toggle("Daily reminder", isOn: $reminderEnabled.animation())
                    if reminderEnabled {
                        DatePicker("Time", selection: $reminderTime, displayedComponents: .hourAndMinute)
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
        
        let habit: Habit
        if let existing = habitToEdit {
            existing.name = trimmedName
            existing.habitDescription = finalDescription
            existing.reminderTime = finalReminderTime
            existing.scheduledWeekdays = finalWeekdays
            habit = existing
        } else {
            habit = Habit(name: trimmedName, habitDescription: finalDescription, reminderTime: finalReminderTime)
            modelContext.insert(habit)
        }

        NotificationManager.schedule(for: habit)
        WidgetRefresher.reloadAll()
        dismiss()
    }
}
