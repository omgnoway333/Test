import SwiftUI
import SwiftData
import VisionKit

private struct ScannedCode: Identifiable, Hashable {
    let id = UUID()
    let value: String
}

/// Live barcode scanner with a manual-entry fallback.
struct BarcodeScanView: View {
    let day: Date
    let onDone: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var scanned: ScannedCode?
    @State private var manualCode = ""
    @State private var scannerID = UUID()

    private var scannerAvailable: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ZStack {
                    if scannerAvailable {
                        BarcodeScannerRepresentable { code in
                            scanned = ScannedCode(value: code)
                        }
                        .id(scannerID)
                        .ignoresSafeArea(edges: .horizontal)

                        RoundedRectangle(cornerRadius: 16)
                            .strokeBorder(.white.opacity(0.85), style: StrokeStyle(lineWidth: 3, dash: [12, 8]))
                            .frame(width: 280, height: 160)
                            .allowsHitTesting(false)
                    } else {
                        ContentUnavailableView(
                            "Scanner unavailable",
                            systemImage: "barcode.viewfinder",
                            description: Text("Camera scanning needs a device with a camera and camera access allowed in Settings. You can type the barcode number below instead.")
                        )
                    }
                }
                .frame(maxHeight: .infinity)
                .background(Color.black.opacity(scannerAvailable ? 1 : 0))

                VStack(alignment: .leading, spacing: 8) {
                    Text(scannerAvailable ? "Point the camera at a product barcode, or enter it:" : "Enter the barcode number:")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    HStack {
                        TextField("e.g. 5000159484695", text: $manualCode)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.roundedBorder)
                        Button("Look up") {
                            scanned = ScannedCode(value: manualCode)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(manualCode.filter(\.isNumber).count < 6)
                    }
                }
                .padding()
                .background(.bar)
            }
            .navigationTitle("Scan barcode")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .navigationDestination(item: $scanned) { code in
                BarcodeProductView(barcode: code.value, day: day, onLogged: onDone)
            }
            .onChange(of: scanned) { _, newValue in
                // Coming back from the product screen: restart the scanner.
                if newValue == nil { scannerID = UUID() }
            }
        }
    }
}

/// Wraps VisionKit's `DataScannerViewController` for barcode recognition.
struct BarcodeScannerRepresentable: UIViewControllerRepresentable {
    let onBarcode: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce, .code128, .itf14])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        if !scanner.isScanning && !context.coordinator.hasScanned {
            try? scanner.startScanning()
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onBarcode: onBarcode) }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onBarcode: (String) -> Void
        var hasScanned = false

        init(onBarcode: @escaping (String) -> Void) {
            self.onBarcode = onBarcode
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            handle(addedItems, scanner: dataScanner)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            handle([item], scanner: dataScanner)
        }

        private func handle(_ items: [RecognizedItem], scanner: DataScannerViewController) {
            guard !hasScanned else { return }
            for item in items {
                if case .barcode(let barcode) = item, let payload = barcode.payloadStringValue {
                    hasScanned = true
                    scanner.stopScanning()
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    onBarcode(payload)
                    return
                }
            }
        }
    }
}

/// Looks up a scanned barcode and lets the user pick an amount and log it.
struct BarcodeProductView: View {
    let barcode: String
    let day: Date
    let onLogged: () -> Void

    @Environment(\.modelContext) private var modelContext

    @State private var product: FoodProduct?
    @State private var errorMessage: String?
    @State private var amount: Double = 100
    @State private var useServings = false
    @State private var meal = MealType.suggested()

    var body: some View {
        Group {
            if let product {
                productForm(product)
            } else if let errorMessage {
                ContentUnavailableView {
                    Label("Not found", systemImage: "questionmark.app")
                } description: {
                    Text(errorMessage)
                } actions: {
                    Button("Try again") { Task { await load() } }
                }
            } else {
                ProgressView("Looking up \(barcode)…")
            }
        }
        .navigationTitle("Product")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        errorMessage = nil
        do {
            let found = try await OpenFoodFactsClient().product(barcode: barcode)
            // Default to one serving when the label gives one, else 100 g.
            if found.kcalPer100g == nil {
                useServings = true
                amount = 1
            } else if let grams = found.servingGrams {
                amount = grams
            }
            product = found
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @ViewBuilder
    private func productForm(_ product: FoodProduct) -> some View {
        let totals = nutrition(for: product)
        Form {
            Section {
                HStack(spacing: 14) {
                    AsyncImage(url: product.imageURL) { image in
                        image.resizable().scaledToFit()
                    } placeholder: {
                        Image(systemName: "shippingbox").foregroundStyle(.secondary)
                    }
                    .frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(product.name).font(.headline)
                        if let brand = product.brand { Text(brand).foregroundStyle(.secondary) }
                        Text(product.barcode).font(.caption.monospaced()).foregroundStyle(.tertiary)
                    }
                }
            }

            Section("Amount") {
                if product.kcalPer100g != nil && product.kcalPerServing != nil {
                    Picker("Measure in", selection: $useServings) {
                        Text("Grams").tag(false)
                        Text("Servings").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: useServings) { _, servings in
                        amount = servings ? 1 : (product.servingGrams ?? 100)
                    }
                }
                HStack {
                    TextField("Amount", value: $amount, format: .number)
                        .keyboardType(.decimalPad)
                    Text(useServings ? "serving(s)" : "g / ml").foregroundStyle(.secondary)
                    Stepper("", value: $amount, in: 0...5000, step: useServings ? 0.5 : 10)
                        .labelsHidden()
                }
                if let size = product.servingSize, !size.isEmpty {
                    Text("1 serving = \(size)").font(.caption).foregroundStyle(.secondary)
                }
            }

            Section("Nutrition") {
                LabeledContent("Calories", value: "\(totals.calories.rounded0) kcal")
                LabeledContent("Protein", value: "\(totals.protein.rounded0) g")
                LabeledContent("Carbs", value: "\(totals.carbs.rounded0) g")
                LabeledContent("Fat", value: "\(totals.fat.rounded0) g")
                if let per100 = product.kcalPer100g {
                    Text("\(per100.rounded0) kcal per 100 g").font(.caption).foregroundStyle(.secondary)
                }
            }

            Section {
                Picker("Meal", selection: $meal) {
                    ForEach(MealType.allCases) { Text($0.title).tag($0) }
                }
            }

            Section {
                Button {
                    log(product, nutrition: totals)
                } label: {
                    Text("Log \(totals.calories.rounded0) kcal").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(amount <= 0)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            Section {
                Text("Data from Open Food Facts, a community database. Check against the label if something looks off.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private struct Nutrition { var calories, protein, carbs, fat: Double }

    private func nutrition(for product: FoodProduct) -> Nutrition {
        if useServings {
            // Prefer the label's per-serving values; otherwise derive from per-100 g.
            if let kcal = product.kcalPerServing {
                return Nutrition(
                    calories: kcal * amount,
                    protein: (product.proteinPerServing ?? 0) * amount,
                    carbs: (product.carbsPerServing ?? 0) * amount,
                    fat: (product.fatPerServing ?? 0) * amount
                )
            }
            let grams = (product.servingGrams ?? 100) * amount
            return per100(product, grams: grams)
        }
        return per100(product, grams: amount)
    }

    private func per100(_ product: FoodProduct, grams: Double) -> Nutrition {
        let f = grams / 100
        return Nutrition(
            calories: (product.kcalPer100g ?? 0) * f,
            protein: (product.proteinPer100g ?? 0) * f,
            carbs: (product.carbsPer100g ?? 0) * f,
            fat: (product.fatPer100g ?? 0) * f
        )
    }

    private func log(_ product: FoodProduct, nutrition: Nutrition) {
        let portion = useServings
            ? "\(amount.formatted()) serving\(amount == 1 ? "" : "s")"
            : "\(amount.formatted()) g"
        modelContext.insert(FoodEntry(
            name: product.displayName,
            calories: nutrition.calories,
            protein: nutrition.protein,
            carbs: nutrition.carbs,
            fat: nutrition.fat,
            portion: portion,
            meal: meal,
            source: .barcode,
            date: .logTimestamp(for: day),
            barcode: product.barcode
        ))
        onLogged()
    }
}
