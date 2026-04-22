import Foundation

// MARK: - Open Food Facts response shapes

private struct OFFSearchResponse: Decodable {
    let products: [OFFProduct]
}

private struct OFFBarcodeResponse: Decodable {
    let status: Int
    let product: OFFProduct?
}

private struct OFFProduct: Decodable {
    let product_name: String?
    let nutriments: OFFNutriments?
    let nutrition_grades: String?
}

private struct OFFNutriments: Decodable {
    let energy_kcal_100g: Double?
    let proteins_100g: Double?
    let carbohydrates_100g: Double?
    let sugars_100g: Double?
    let fat_100g: Double?
    let saturated_fat_100g: Double?
    let fiber_100g: Double?
    let sodium_100g: Double?
    let potassium_100g: Double?
    let calcium_100g: Double?
    let iron_100g: Double?
    let vitamin_a_100g: Double?
    let vitamin_c_100g: Double?
    let vitamin_d_100g: Double?

    enum CodingKeys: String, CodingKey {
        case energy_kcal_100g = "energy-kcal_100g"
        case proteins_100g
        case carbohydrates_100g
        case sugars_100g
        case fat_100g
        case saturated_fat_100g = "saturated-fat_100g"
        case fiber_100g
        case sodium_100g
        case potassium_100g
        case calcium_100g
        case iron_100g
        case vitamin_a_100g = "vitamin-a_100g"
        case vitamin_c_100g = "vitamin-c_100g"
        case vitamin_d_100g = "vitamin-d_100g"
    }
}

// MARK: - USDA FoodData Central response shapes

private struct USDASearchResponse: Decodable {
    let foods: [USDAFood]
}

private struct USDAFood: Decodable {
    let description: String
    let foodNutrients: [USDANutrient]
}

private struct USDANutrient: Decodable {
    let nutrientId: Int
    let value: Double?
}

// MARK: - NutritionService

actor NutritionService {
    static let shared = NutritionService()

    // Inject via Settings or build config
    private let usdaApiKey: String = {
        Bundle.main.object(forInfoDictionaryKey: "USDA_API_KEY") as? String ?? "DEMO_KEY"
    }()

    // MARK: - Public API

    /// Fetch nutrition for a food name. Tries Open Food Facts first, falls back to USDA.
    func fetchNutrition(for query: String) async throws -> NutritionData {
        if let data = try? await fetchFromOpenFoodFacts(query: query) {
            return data
        }
        return try await fetchFromUSDA(query: query)
    }

    /// Fetch nutrition for a packaged food barcode from Open Food Facts.
    func fetchNutrition(barcode: String) async throws -> NutritionData {
        try await fetchFromOpenFoodFacts(barcode: barcode)
    }

    // MARK: - Open Food Facts

    private func fetchFromOpenFoodFacts(query: String) async throws -> NutritionData {
        var components = URLComponents(string: "https://world.openfoodfacts.org/cgi/search.pl")!
        components.queryItems = [
            URLQueryItem(name: "search_terms", value: query),
            URLQueryItem(name: "json", value: "true"),
            URLQueryItem(name: "page_size", value: "5"),
            URLQueryItem(name: "fields", value: "product_name,nutriments,nutrition_grades"),
        ]
        guard let url = components.url else { throw NutritionError.invalidURL }

        var request = URLRequest(url: url)
        request.setValue("NutriLens iOS App - contact@nutrilens.app", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw NutritionError.serverError
        }

        let decoded = try JSONDecoder().decode(OFFSearchResponse.self, from: data)
        guard let product = decoded.products.first(where: {
            ($0.product_name?.isEmpty == false) && ($0.nutriments?.energy_kcal_100g != nil)
        }) else {
            throw NutritionError.noResults
        }

        return nutrition(from: product, query: query)
    }

    private func fetchFromOpenFoodFacts(barcode: String) async throws -> NutritionData {
        var components = URLComponents(string: "https://world.openfoodfacts.org/api/v2/product/\(barcode).json")!
        components.queryItems = [
            URLQueryItem(name: "fields", value: "product_name,nutriments,nutrition_grades"),
        ]
        guard let url = components.url else { throw NutritionError.invalidURL }

        var request = URLRequest(url: url)
        request.setValue("NutriLens iOS App - contact@nutrilens.app", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw NutritionError.serverError
        }

        let decoded = try JSONDecoder().decode(OFFBarcodeResponse.self, from: data)
        guard decoded.status == 1,
              let product = decoded.product,
              product.product_name?.isEmpty == false,
              product.nutriments?.energy_kcal_100g != nil else {
            throw NutritionError.noResults
        }

        return nutrition(from: product, query: barcode)
    }

    private func nutrition(from product: OFFProduct, query: String) -> NutritionData {
        let n = product.nutriments
        return NutritionData(
            foodName: product.product_name ?? query.capitalized,
            source: .openFoodFacts,
            nutriScore: product.nutrition_grades?.uppercased(),
            kcalPer100g: n?.energy_kcal_100g ?? 0,
            proteinPer100g: n?.proteins_100g ?? 0,
            carbsPer100g: n?.carbohydrates_100g ?? 0,
            sugarPer100g: n?.sugars_100g ?? 0,
            fatPer100g: n?.fat_100g ?? 0,
            saturatedFatPer100g: n?.saturated_fat_100g ?? 0,
            fiberPer100g: n?.fiber_100g ?? 0,
            sodiumPer100g: n?.sodium_100g.map { $0 * 1000 },  // kg → mg
            potassiumPer100g: n?.potassium_100g,
            calciumPer100g: n?.calcium_100g,
            ironPer100g: n?.iron_100g,
            vitaminAPer100g: n?.vitamin_a_100g,
            vitaminCPer100g: n?.vitamin_c_100g,
            vitaminDPer100g: n?.vitamin_d_100g
        )
    }

    // MARK: - USDA FoodData Central

    private func fetchFromUSDA(query: String) async throws -> NutritionData {
        var components = URLComponents(string: "https://api.nal.usda.gov/fdc/v1/foods/search")!
        components.queryItems = [
            URLQueryItem(name: "query", value: query),
            URLQueryItem(name: "pageSize", value: "1"),
            URLQueryItem(name: "api_key", value: usdaApiKey),
        ]
        guard let url = components.url else { throw NutritionError.invalidURL }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw NutritionError.serverError
        }

        let decoded = try JSONDecoder().decode(USDASearchResponse.self, from: data)
        guard let food = decoded.foods.first else { throw NutritionError.noResults }

        return nutrition(from: food)
    }

    private func nutrition(from food: USDAFood) -> NutritionData {
        // USDA nutrient IDs: https://fdc.nal.usda.gov/food-details/747447/nutrients
        func nutrient(_ id: Int) -> Double? { food.foodNutrients.first(where: { $0.nutrientId == id })?.value }

        return NutritionData(
            foodName: food.description.capitalized,
            source: .usda,
            nutriScore: nil,
            kcalPer100g: nutrient(1008) ?? 0,
            proteinPer100g: nutrient(1003) ?? 0,
            carbsPer100g: nutrient(1005) ?? 0,
            sugarPer100g: nutrient(2000) ?? 0,
            fatPer100g: nutrient(1004) ?? 0,
            saturatedFatPer100g: nutrient(1258) ?? 0,
            fiberPer100g: nutrient(1079) ?? 0,
            sodiumPer100g: nutrient(1093),
            potassiumPer100g: nutrient(1092),
            calciumPer100g: nutrient(1087),
            ironPer100g: nutrient(1089),
            vitaminAPer100g: nutrient(1106),
            vitaminCPer100g: nutrient(1162),
            vitaminDPer100g: nutrient(1114)
        )
    }
}

// MARK: - Errors

enum NutritionError: LocalizedError {
    case invalidURL
    case serverError
    case noResults

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid URL for food database request."
        case .serverError: return "The food database returned an error. Please try again."
        case .noResults: return "No nutritional data found for that food."
        }
    }
}
