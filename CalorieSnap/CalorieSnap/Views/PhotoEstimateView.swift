import SwiftUI
import SwiftData

/// Sends a food photo to Claude, shows the per-item estimate for review and
/// editing, then logs the chosen items.
struct PhotoEstimateView: View {
    let image: UIImage
    let day: Date
    let onDone: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var hint = ""
    @State private var isEstimating = false
    @State private var errorMessage: String?
    @State private var items: [EditableItem] = []
    @State private var notes = ""
    @State private var hasEstimate = false
    @State private var meal = MealType.suggested()

    struct EditableItem: Identifiable {
        let id = UUID()
        var include = true
        var item: EstimatedFoodItem
    }

    private var included: [EstimatedFoodItem] { items.filter(\.include).map(\.item) }
    private var totalCalories: Double { included.reduce(0) { $0 + $1.calories } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity, maxHeight: 240)
                        .clipped()
                        .listRowInsets(EdgeInsets())
                }

                Section {
                    TextField("Optional details, e.g. “large portion, fried in olive oil”", text: $hint, axis: .vertical)
                        .lineLimit(1...3)
                    Button {
                        Task { await runEstimate() }
                    } label: {
                        HStack {
                            if isEstimating { ProgressView().padding(.trailing, 4) }
                            Text(isEstimating ? "Estimating…" : (hasEstimate ? "Re-estimate" : "Estimate calories"))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isEstimating)
                } footer: {
                    Text("The photo is sent to Anthropic's Claude API for analysis. Estimates are approximate — adjust anything that looks off.")
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.red)
                    }
                }

                if hasEstimate {
                    if items.isEmpty {
                        Section {
                            Text("No food was recognised in this photo.")
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Section("Items") {
                            ForEach($items) { $entry in
                                EstimatedItemRow(entry: $entry)
                            }
                            .onDelete { items.remove(atOffsets: $0) }
                        }

                        Section {
                            LabeledContent("Total", value: "\(totalCalories.rounded0) kcal")
                                .font(.headline)
                            Picker("Meal", selection: $meal) {
                                ForEach(MealType.allCases) { Text($0.title).tag($0) }
                            }
                        } footer: {
                            if !notes.isEmpty { Text(notes) }
                        }
                    }
                }
            }
            .navigationTitle("Photo estimate")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Log") { logItems() }
                        .disabled(included.isEmpty || isEstimating)
                }
            }
            .task {
                // Start straight away when a key is configured; the user can add details and re-estimate.
                if ClaudeFoodEstimator().apiKey?.isEmpty == false && !hasEstimate {
                    await runEstimate()
                }
            }
        }
    }

    private func runEstimate() async {
        isEstimating = true
        errorMessage = nil
        defer { isEstimating = false }
        do {
            let estimate = try await ClaudeFoodEstimator().estimate(image: image, hint: hint)
            items = estimate.items.map { EditableItem(item: $0) }
            notes = estimate.notes
            hasEstimate = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func logItems() {
        let thumbnail = image.thumbnailData()
        let date = Date.logTimestamp(for: day)
        for item in included {
            modelContext.insert(FoodEntry(
                name: item.name,
                calories: item.calories,
                protein: item.protein,
                carbs: item.carbs,
                fat: item.fat,
                portion: item.portion,
                meal: meal,
                source: .photo,
                date: date,
                photo: thumbnail
            ))
        }
        onDone()
    }
}

private struct EstimatedItemRow: View {
    @Binding var entry: PhotoEstimateView.EditableItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Toggle("", isOn: $entry.include)
                    .labelsHidden()
                    .toggleStyle(CheckboxToggleStyle())
                TextField("Name", text: $entry.item.name)
                    .font(.headline)
                ConfidenceBadge(confidence: entry.item.confidence)
            }
            HStack {
                TextField("Portion", text: $entry.item.portion)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                TextField("kcal", value: $entry.item.calories, format: .number.precision(.fractionLength(0)))
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 70)
                Text("kcal").foregroundStyle(.secondary)
            }
            Text("P \(entry.item.protein.rounded0) g · C \(entry.item.carbs.rounded0) g · F \(entry.item.fat.rounded0) g")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .opacity(entry.include ? 1 : 0.45)
        .padding(.vertical, 2)
    }
}

private struct ConfidenceBadge: View {
    let confidence: String

    private var color: Color {
        switch confidence {
        case "high": .green
        case "medium": .orange
        default: .red
        }
    }

    var body: some View {
        Text(confidence.capitalized)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.15), in: Capsule())
            .foregroundStyle(color)
            .accessibilityLabel("\(confidence) confidence")
    }
}

private struct CheckboxToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            Image(systemName: configuration.isOn ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(configuration.isOn ? Color.accentColor : .secondary)
        }
        .buttonStyle(.plain)
    }
}
