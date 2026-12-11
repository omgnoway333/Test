import Foundation
import UIKit

/// One food item Claude identified in a photo.
struct EstimatedFoodItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var portion: String
    var calories: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var confidence: String

    enum CodingKeys: String, CodingKey {
        case name, portion, calories, confidence
        case protein = "protein_g"
        case carbs = "carbs_g"
        case fat = "fat_g"
    }
}

struct FoodPhotoEstimate: Codable {
    var containsFood: Bool
    var items: [EstimatedFoodItem]
    var notes: String

    enum CodingKeys: String, CodingKey {
        case items, notes
        case containsFood = "contains_food"
    }
}

enum EstimatorError: LocalizedError {
    case missingAPIKey
    case imageEncodingFailed
    case api(String)
    case refused
    case truncated
    case unreadableResponse

    var errorDescription: String? {
        switch self {
        case .missingAPIKey: "Add your Anthropic API key in Settings to estimate calories from photos."
        case .imageEncodingFailed: "Couldn't prepare that photo. Please try another."
        case .api(let message): message
        case .refused: "Claude couldn't analyse this photo. Try a different one or add the food manually."
        case .truncated: "The estimate was cut off. Please try again."
        case .unreadableResponse: "Couldn't read the estimate. Please try again."
        }
    }
}

/// Sends a food photo to the Claude Messages API and gets back a structured
/// calorie / macro estimate for each item on the plate.
///
/// Swift has no official Anthropic SDK, so this calls the REST API directly.
struct ClaudeFoodEstimator {
    static let model = "claude-opus-5-5"

    var apiKey: String?

    init(apiKey: String? = KeychainStore.string(for: KeychainStore.anthropicAPIKey)) {
        self.apiKey = apiKey
    }

    func estimate(image: UIImage, hint: String?) async throws -> FoodPhotoEstimate {
        guard let apiKey, !apiKey.isEmpty else { throw EstimatorError.missingAPIKey }
        guard let jpeg = image.resizedForUpload().jpegData(compressionQuality: 0.8) else {
            throw EstimatorError.imageEncodingFailed
        }

        var prompt = "Estimate the calories and macros for the food in this photo."
        if let hint = hint?.trimmingCharacters(in: .whitespacesAndNewlines), !hint.isEmpty {
            prompt += "\n\nExtra details from the user (trust these over what you see if they conflict): \(hint)"
        }

        let body: [String: Any] = [
            "model": Self.model,
            "max_tokens": 16000,
            // If a safety classifier declines, let the API retry on a suitable fallback model.
            "fallbacks": "default",
            "output_config": [
                "effort": "medium",
                "format": ["type": "json_schema", "schema": Self.schema],
            ],
            "system": Self.systemPrompt,
            "messages": [[
                "role": "user",
                "content": [
                    [
                        "type": "image",
                        "source": [
                            "type": "base64",
                            "media_type": "image/jpeg",
                            "data": jpeg.base64EncodedString(),
                        ],
                    ],
                    ["type": "text", "text": prompt],
                ],
            ]],
        ]

        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 180
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]

        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let message = (json?["error"] as? [String: Any])?["message"] as? String
            switch http.statusCode {
            case 401: throw EstimatorError.api("Your Anthropic API key was rejected. Check it in Settings.")
            case 429: throw EstimatorError.api("Rate limited by the Anthropic API. Wait a moment and try again.")
            case 529: throw EstimatorError.api("The Anthropic API is overloaded right now. Please try again shortly.")
            default: throw EstimatorError.api(message ?? "Anthropic API error (\(http.statusCode)).")
            }
        }

        guard let json else { throw EstimatorError.unreadableResponse }
        switch json["stop_reason"] as? String {
        case "refusal": throw EstimatorError.refused
        case "max_tokens": throw EstimatorError.truncated
        default: break
        }

        let blocks = json["content"] as? [[String: Any]] ?? []
        guard let text = blocks.first(where: { $0["type"] as? String == "text" })?["text"] as? String,
              let textData = text.data(using: .utf8),
              let estimate = try? JSONDecoder().decode(FoodPhotoEstimate.self, from: textData)
        else { throw EstimatorError.unreadableResponse }

        return estimate
    }

    private static let systemPrompt = """
    You are a nutrition assistant inside a calorie-tracking app. The user photographs a meal, \
    snack or drink and you estimate what they are about to eat.

    - List each distinct food or drink as its own item (e.g. "Grilled chicken breast", \
    "White rice", "Caesar dressing"). Combine tiny garnishes into the item they belong to.
    - Estimate portion size from visual cues: plate and cutlery size, hands, packaging, \
    typical serving sizes. Describe the portion in plain terms with an approximate weight, \
    e.g. "about 1 cup (180 g)".
    - Account for likely hidden calories such as cooking oil, butter, sauces and dressings.
    - Give calories in kcal and protein, carbs and fat in grams for the portion shown, not per 100 g.
    - Confidence is "high" for clearly identifiable, standard portions; "medium" when size or \
    preparation is uncertain; "low" when you are mostly guessing.
    - If you can see a nutrition label, use its values.
    - If the photo shows no food or drink, set contains_food to false and return no items.
    - Keep notes to one or two short sentences on the main sources of uncertainty.
    """

    private static let schema: [String: Any] = [
        "type": "object",
        "properties": [
            "contains_food": ["type": "boolean"],
            "items": [
                "type": "array",
                "items": [
                    "type": "object",
                    "properties": [
                        "name": ["type": "string"],
                        "portion": ["type": "string"],
                        "calories": ["type": "number"],
                        "protein_g": ["type": "number"],
                        "carbs_g": ["type": "number"],
                        "fat_g": ["type": "number"],
                        "confidence": ["type": "string", "enum": ["low", "medium", "high"]],
                    ],
                    "required": ["name", "portion", "calories", "protein_g", "carbs_g", "fat_g", "confidence"],
                    "additionalProperties": false,
                ],
            ],
            "notes": ["type": "string"],
        ],
        "required": ["contains_food", "items", "notes"],
        "additionalProperties": false,
    ]
}

extension UIImage {
    /// Downscales so the longest edge is at most `maxDimension` points (at scale 1).
    /// Keeps uploads small and fast; larger images don't improve the estimate.
    func resizedForUpload(maxDimension: CGFloat = 1568) -> UIImage {
        let pixelWidth = size.width * scale
        let pixelHeight = size.height * scale
        let largest = max(pixelWidth, pixelHeight)
        guard largest > maxDimension else { return self }
        let factor = maxDimension / largest
        let newSize = CGSize(width: (pixelWidth * factor).rounded(), height: (pixelHeight * factor).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    /// Small JPEG for storing alongside a log entry.
    func thumbnailData() -> Data? {
        resizedForUpload(maxDimension: 400).jpegData(compressionQuality: 0.6)
    }
}
