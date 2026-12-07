import Foundation
import SwiftData

enum MealType: String, CaseIterable, Identifiable, Codable {
    case breakfast, lunch, dinner, snack

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var icon: String {
        switch self {
        case .breakfast: "sunrise"
        case .lunch: "sun.max"
        case .dinner: "moon.stars"
        case .snack: "carrot"
        }
    }

    /// A sensible default meal based on the time of day.
    static func suggested(for date: Date = .now) -> MealType {
        switch Calendar.current.component(.hour, from: date) {
        case 4..<11: .breakfast
        case 11..<15: .lunch
        case 17..<22: .dinner
        default: .snack
        }
    }
}

enum EntrySource: String, Codable {
    case barcode, photo, manual

    var icon: String {
        switch self {
        case .barcode: "barcode.viewfinder"
        case .photo: "camera"
        case .manual: "pencil"
        }
    }
}

@Model
final class FoodEntry {
    var name: String
    var calories: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    /// Human-readable amount, e.g. "150 g", "1 serving (30 g)", "1 medium bowl".
    var portion: String
    var mealRaw: String
    var sourceRaw: String
    var date: Date
    var barcode: String?
    @Attribute(.externalStorage) var photo: Data?

    init(
        name: String,
        calories: Double,
        protein: Double = 0,
        carbs: Double = 0,
        fat: Double = 0,
        portion: String = "",
        meal: MealType,
        source: EntrySource,
        date: Date = .now,
        barcode: String? = nil,
        photo: Data? = nil
    ) {
        self.name = name
        self.calories = calories
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
        self.portion = portion
        self.mealRaw = meal.rawValue
        self.sourceRaw = source.rawValue
        self.date = date
        self.barcode = barcode
        self.photo = photo
    }

    var meal: MealType {
        get { MealType(rawValue: mealRaw) ?? .snack }
        set { mealRaw = newValue.rawValue }
    }

    var source: EntrySource {
        EntrySource(rawValue: sourceRaw) ?? .manual
    }
}

extension Date {
    /// The timestamp to give a new entry logged while viewing `day`:
    /// now if `day` is today, otherwise midday on that day.
    static func logTimestamp(for day: Date) -> Date {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return .now }
        return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
    }
}

extension Double {
    /// Whole-number string for kcal / gram display.
    var rounded0: String { formatted(.number.precision(.fractionLength(0))) }
}
