import SwiftUI
import SwiftData
import PhotosUI

/// What's being added, presented as a sheet.
enum AddFlow: Identifiable {
    case barcode
    case manual
    case photo(UIImage)
    case edit(FoodEntry)

    var id: String {
        switch self {
        case .barcode: "barcode"
        case .manual: "manual"
        case .photo(let image): "photo-\(ObjectIdentifier(image).hashValue)"
        case .edit(let entry): "edit-\(entry.persistentModelID.hashValue)"
        }
    }
}

struct TodayView: View {
    @State private var day = Calendar.current.startOfDay(for: .now)
    @State private var activeFlow: AddFlow?

    @State private var showingCamera = false
    @State private var capturedImage: UIImage?
    @State private var showingPhotoLibrary = false
    @State private var libraryItem: PhotosPickerItem?

    private var isToday: Bool { Calendar.current.isDateInToday(day) }

    var body: some View {
        NavigationStack {
            DayView(day: day) { entry in activeFlow = .edit(entry) }
                .id(day)
                .navigationTitle(isToday ? "Today" : day.formatted(.dateTime.weekday(.wide).day().month()))
                .toolbar {
                    ToolbarItemGroup(placement: .topBarLeading) {
                        Button { shiftDay(by: -1) } label: { Image(systemName: "chevron.left") }
                            .accessibilityLabel("Previous day")
                        Button { shiftDay(by: 1) } label: { Image(systemName: "chevron.right") }
                            .accessibilityLabel("Next day")
                            .disabled(isToday)
                    }
                    ToolbarItem(placement: .topBarTrailing) { addMenu }
                }
                .safeAreaInset(edge: .bottom) { quickAddBar }
        }
        .sheet(item: $activeFlow) { flow in
            switch flow {
            case .barcode:
                BarcodeScanView(day: day) { activeFlow = nil }
            case .manual:
                ManualEntryView(day: day)
            case .photo(let image):
                PhotoEstimateView(image: image, day: day) { activeFlow = nil }
            case .edit(let entry):
                ManualEntryView(day: day, entry: entry)
            }
        }
        .fullScreenCover(isPresented: $showingCamera, onDismiss: presentCapturedPhoto) {
            CameraPicker(image: $capturedImage)
                .ignoresSafeArea()
        }
        .photosPicker(isPresented: $showingPhotoLibrary, selection: $libraryItem, matching: .images)
        .onChange(of: libraryItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    activeFlow = .photo(image)
                }
                libraryItem = nil
            }
        }
    }

    private var addMenu: some View {
        Menu {
            Button { activeFlow = .barcode } label: { Label("Scan barcode", systemImage: "barcode.viewfinder") }
            Button { openCamera() } label: { Label("Take photo", systemImage: "camera") }
            Button { showingPhotoLibrary = true } label: { Label("Choose photo", systemImage: "photo") }
            Button { activeFlow = .manual } label: { Label("Add manually", systemImage: "pencil") }
        } label: {
            Image(systemName: "plus.circle.fill").font(.title3)
        }
        .accessibilityLabel("Add food")
    }

    private var quickAddBar: some View {
        HStack(spacing: 12) {
            QuickAddButton(title: "Scan", systemImage: "barcode.viewfinder") { activeFlow = .barcode }
            QuickAddButton(title: "Photo", systemImage: "camera.fill") { openCamera() }
            QuickAddButton(title: "Manual", systemImage: "square.and.pencil") { activeFlow = .manual }
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func openCamera() {
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            showingCamera = true
        } else {
            // Simulator / devices without a camera: fall back to the photo library.
            showingPhotoLibrary = true
        }
    }

    private func presentCapturedPhoto() {
        if let capturedImage {
            activeFlow = .photo(capturedImage)
            self.capturedImage = nil
        }
    }

    private func shiftDay(by days: Int) {
        guard let newDay = Calendar.current.date(byAdding: .day, value: days, to: day) else { return }
        day = min(Calendar.current.startOfDay(for: newDay), Calendar.current.startOfDay(for: .now))
    }
}

private struct QuickAddButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage).font(.title3)
                Text(title).font(.caption.weight(.medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
        .buttonStyle(.bordered)
    }
}

/// The ring, macro totals and meal-grouped list for a single day.
struct DayView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("dailyCalorieGoal") private var goal: Double = 2000
    @Query private var entries: [FoodEntry]

    let onSelect: (FoodEntry) -> Void

    init(day: Date, onSelect: @escaping (FoodEntry) -> Void) {
        let start = Calendar.current.startOfDay(for: day)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start
        _entries = Query(
            filter: #Predicate<FoodEntry> { $0.date >= start && $0.date < end },
            sort: \FoodEntry.date
        )
        self.onSelect = onSelect
    }

    private var totalCalories: Double { entries.reduce(0) { $0 + $1.calories } }

    var body: some View {
        List {
            Section {
                VStack(spacing: 16) {
                    CalorieRingView(consumed: totalCalories, goal: goal)
                        .frame(height: 180)
                    HStack {
                        MacroColumn(title: "Protein", grams: entries.reduce(0) { $0 + $1.protein }, color: .blue)
                        MacroColumn(title: "Carbs", grams: entries.reduce(0) { $0 + $1.carbs }, color: .orange)
                        MacroColumn(title: "Fat", grams: entries.reduce(0) { $0 + $1.fat }, color: .pink)
                    }
                }
                .padding(.vertical, 8)
            }

            if entries.isEmpty {
                Section {
                    ContentUnavailableView(
                        "Nothing logged yet",
                        systemImage: "fork.knife.circle",
                        description: Text("Scan a barcode, snap a photo of your meal, or add food manually.")
                    )
                }
            }

            ForEach(MealType.allCases) { meal in
                let mealEntries = entries.filter { $0.meal == meal }
                if !mealEntries.isEmpty {
                    Section {
                        ForEach(mealEntries) { entry in
                            Button { onSelect(entry) } label: { EntryRow(entry: entry) }
                                .buttonStyle(.plain)
                        }
                        .onDelete { offsets in
                            for index in offsets { modelContext.delete(mealEntries[index]) }
                        }
                    } header: {
                        HStack {
                            Label(meal.title, systemImage: meal.icon)
                            Spacer()
                            Text("\(mealEntries.reduce(0) { $0 + $1.calories }.rounded0) kcal")
                        }
                    }
                }
            }
        }
    }
}

private struct MacroColumn: View {
    let title: String
    let grams: Double
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            Text("\(grams.rounded0) g").font(.headline).foregroundStyle(color)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct EntryRow: View {
    let entry: FoodEntry

    var body: some View {
        HStack(spacing: 12) {
            if let data = entry.photo, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                Image(systemName: entry.source.icon)
                    .frame(width: 44, height: 44)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                    .foregroundStyle(Color.accentColor)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name).font(.body).lineLimit(2)
                if !entry.portion.isEmpty {
                    Text(entry.portion).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text("\(entry.calories.rounded0) kcal")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }
}

struct CalorieRingView: View {
    let consumed: Double
    let goal: Double

    private var progress: Double { goal > 0 ? consumed / goal : 0 }
    private var remaining: Double { goal - consumed }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.15), lineWidth: 18)
            Circle()
                .trim(from: 0, to: min(progress, 1))
                .stroke(progress > 1 ? Color.red : Color.accentColor,
                        style: StrokeStyle(lineWidth: 18, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut, value: progress)
            VStack(spacing: 2) {
                Text(consumed.rounded0)
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("of \(goal.rounded0) kcal").font(.caption).foregroundStyle(.secondary)
                Text(remaining >= 0 ? "\(remaining.rounded0) left" : "\((-remaining).rounded0) over")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(remaining >= 0 ? Color.accentColor : .red)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
