import Foundation

struct Car: Identifiable, Hashable {
    let id = UUID()
    let make: String
    let model: String
    let trim: String
    let bodyType: String
    let fuelType: String
    let newPrice: Double
    let usedPriceLow: Double
    let usedPriceHigh: Double
    let imageSystemName: String

    var usedPriceRangeText: String {
        "\(usedPriceLow.formattedGBP) - \(usedPriceHigh.formattedGBP)"
    }

    /// Best-effort deep link to Carwow's new-car deals page for this make/model.
    /// Carwow doesn't offer a public API, so this reconstructs their known
    /// `/make/model` URL scheme; if a specific slug is wrong it still lands
    /// on carwow.co.uk rather than breaking.
    var carwowURL: URL? {
        URL(string: "https://www.carwow.co.uk/\(Car.slug(make))/\(Car.slug(model))")
    }

    /// Best-effort deep link to an Autotrader used-car search filtered by
    /// make/model. Worst case (if a param name changes) this still opens a
    /// live Autotrader search page.
    var autotraderURL: URL? {
        var components = URLComponents(string: "https://www.autotrader.co.uk/car-search")
        components?.queryItems = [
            URLQueryItem(name: "make", value: make),
            URLQueryItem(name: "model", value: model),
            URLQueryItem(name: "sort", value: "relevance"),
        ]
        return components?.url
    }

    private static func slug(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: "&", with: "and")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
    }
}

extension Double {
    var formattedGBP: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencySymbol = "£"
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: self)) ?? "£\(Int(self))"
    }
}
