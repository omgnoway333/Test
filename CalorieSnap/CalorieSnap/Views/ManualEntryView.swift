import SwiftUI
import SwiftData

/// Add a food by hand, or edit an existing log entry.
struct ManualEntryView: View {
    let day: Date
    var entry: FoodEntry?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var portion = ""
    @State private var calories: Double?
    @State private var protein: Double?
    @State private var carbs: Double?
    @State private var fat: Double?
    @State private var meal = MealType.suggested()

    init(day: Date, entry: FoodEntry? = nil) {
        self.day = day
        self.entry = entry
        if let entry {
            _name = State(initialValue: entry.name)
            _portion = State(initialValue: entry.portion)
            _calories = State(initialValue: entry.calories)
            _protein = State(initialValue: entry.protein)
            _carbs = State(initialValue: entry.carbs)
            _fat = State(initialValue: entry.fat)
            _meal = State(initialValue: entry.meal)
        }
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && (calories ?? -1) >= 0
    }

    var body: some View {
        NavigationStack {
            Form {
                if let data = entry?.photo, let image = UIImage(data: data) {
                    Section {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity, maxHeight: 180)
                            .clipped()
                            .listRowInsets(EdgeInsets())
                    }
                }

                Section("Food") {
                    TextField("Name", text: $name)
                    TextField("Portion (optional), e.g. 1 bowl", text: $portion)
                    Picker("Meal", selection: $meal) {
                        ForEach(MealType.allCases) { Text($0.title).tag($0) }
                    }
                }

                Section("Nutrition") {
                    NumberRow(title: "Calories", unit: "kcal", value: $calories)
                    NumberRow(title: "Protein", unit: "g", value: $protein)
                    NumberRow(title: "Carbs", unit: "g", value: $carbs)
                    NumberRow(title: "Fat", unit: "g", value: $fat)
                }

                if let entry {
                    Section {
                        Button("Delete entry", role: .destructive) {
                            modelContext.delete(entry)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(entry == nil ? "Add food" : "Edit entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        if let entry {
            entry.name = trimmedName
            entry.portion = portion
            entry.calories = calories ?? 0
            entry.protein = protein ?? 0
            entry.carbs = carbs ?? 0
            entry.fat = fat ?? 0
            entry.meal = meal
        } else {
            modelContext.insert(FoodEntry(
                name: trimmedName,
                calories: calories ?? 0,
                protein: protein ?? 0,
                carbs: carbs ?? 0,
                fat: fat ?? 0,
                portion: portion,
                meal: meal,
                source: .manual,
                date: .logTimestamp(for: day)
            ))
        }
        dismiss()
    }
}

private struct NumberRow: View {
    let title: String
    let unit: String
    @Binding var value: Double?

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: $value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 90)
            Text(unit)
                .foregroundStyle(.secondary)
                .frame(width: 36, alignment: .leading)
        }
    }
}
