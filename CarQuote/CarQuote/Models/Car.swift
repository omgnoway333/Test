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
