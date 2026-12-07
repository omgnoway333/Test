import Foundation

/// A packaged food product looked up by barcode.
struct FoodProduct: Hashable {
    let barcode: String
    let name: String
    let brand: String?
    let imageURL: URL?

    // Per 100 g / 100 ml
    let kcalPer100g: Double?
    let proteinPer100g: Double?
    let carbsPer100g: Double?
    let fatPer100g: Double?

    // Per serving (when the label provides it)
    let servingSize: String?
    let servingGrams: Double?
    let kcalPerServing: Double?
    let proteinPerServing: Double?
    let carbsPerServing: Double?
    let fatPerServing: Double?

    var displayName: String {
        if let brand, !brand.isEmpty { return "\(name) – \(brand)" }
        return name
    }
}

enum OpenFoodFactsError: LocalizedError {
    case invalidBarcode
    case notFound
    case noCalorieData
    case badResponse

    var errorDescription: String? {
        switch self {
        case .invalidBarcode: "That doesn't look like a valid barcode."
        case .notFound: "This product isn't in the Open Food Facts database yet. Try a photo or add it manually."
        case .noCalorieData: "This product was found, but it has no calorie information. Try a photo or add it manually."
        case .badResponse: "Couldn't read the response from Open Food Facts. Please try again."
        }
    }
}

/// Looks up products in the free, open Open Food Facts database
/// (https://world.openfoodfacts.org). No API key needed.
struct OpenFoodFactsClient {
    func product(barcode rawCode: String) async throws -> FoodProduct {
        let code = rawCode.filter(\.isNumber)
        guard (6...14).contains(code.count) else { throw OpenFoodFactsError.invalidBarcode }

        var components = URLComponents(string: "https://world.openfoodfacts.org/api/v2/product/\(code).json")!
        components.queryItems = [
            URLQueryItem(
                name: "fields",
                value: "product_name,generic_name,brands,nutriments,serving_size,serving_quantity,image_front_small_url"
            ),
        ]
        var request = URLRequest(url: components.url!)
        // Open Food Facts asks API clients to identify themselves.
        request.setValue("CalorieSnap/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode == 404 {
            throw OpenFoodFactsError.notFound
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw OpenFoodFactsError.badResponse
        }
        guard (Self.number(json["status"]) ?? 0) == 1,
              let product = json["product"] as? [String: Any] else {
            throw OpenFoodFactsError.notFound
        }

        let nutriments = product["nutriments"] as? [String: Any] ?? [:]
        func n(_ key: String) -> Double? { Self.number(nutriments[key]) }

        // Prefer kcal; fall back to converting kJ.
        let kcal100 = n("energy-kcal_100g") ?? n("energy-kj_100g").map { $0 / 4.184 } ?? n("energy_100g").map { $0 / 4.184 }
        let kcalServing = n("energy-kcal_serving") ?? n("energy-kj_serving").map { $0 / 4.184 } ?? n("energy_serving").map { $0 / 4.184 }

        guard kcal100 != nil || kcalServing != nil else { throw OpenFoodFactsError.noCalorieData }

        let name = [product["product_name"], product["generic_name"]]
            .compactMap { ($0 as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty } ?? "Unknown product"
        let brand = (product["brands"] as? String)?
            .split(separator: ",").first
            .map { $0.trimmingCharacters(in: .whitespaces) }

        let servingGrams = Self.number(product["serving_quantity"]).flatMap { $0 > 0 ? $0 : nil }

        return FoodProduct(
            barcode: code,
            name: name,
            brand: brand,
            imageURL: (product["image_front_small_url"] as? String).flatMap(URL.init(string:)),
            kcalPer100g: kcal100,
            proteinPer100g: n("proteins_100g"),
            carbsPer100g: n("carbohydrates_100g"),
            fatPer100g: n("fat_100g"),
            servingSize: product["serving_size"] as? String,
            servingGrams: servingGrams,
            kcalPerServing: kcalServing,
            proteinPerServing: n("proteins_serving"),
            carbsPerServing: n("carbohydrates_serving"),
            fatPerServing: n("fat_serving")
        )
    }

    /// Open Food Facts sometimes returns numbers as strings; accept both.
    private static func number(_ value: Any?) -> Double? {
        switch value {
        case let number as NSNumber: number.doubleValue
        case let string as String: Double(string.replacingOccurrences(of: ",", with: "."))
        default: nil
        }
    }
}
