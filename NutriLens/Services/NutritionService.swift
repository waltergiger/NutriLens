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

// MARK: - Swiss Food Composition API response shapes

private struct SwissFoodSearchResult: Decodable {
    let id: Int
    let foodName: String
    let categoryNames: String?
}

private struct SwissFoodValue: Decodable {
    let value: String
    let component: SwissFoodComponent
}

private struct SwissFoodComponent: Decodable {
    let code: String
}

// MARK: - NutritionService

actor NutritionService {
    static let shared = NutritionService()

    // Inject via Settings or build config
    private let usdaApiKey: String = {
        Bundle.main.object(forInfoDictionaryKey: "USDA_API_KEY") as? String ?? "DEMO_KEY"
    }()

    private let openFoodFactsUserAgent = "NutriLens iOS App - contact@nutrilens.app"
    private let swissAPIBaseURL = "https://api.webapp.prod.blv.foodcase-services.com/BLV_WebApp_WS/webresources/BLV-api"
    private let europeanCountries = [
        "switzerland",
        "germany",
        "austria",
        "france",
        "italy",
        "belgium",
        "netherlands",
        "spain",
        "portugal",
        "luxembourg"
    ]

    // MARK: - Public API

    /// Fetch nutrition for a food name using Swiss and European databases first.
    func fetchNutrition(for query: String) async throws -> NutritionData {
        for candidateQuery in prioritizedQueries(for: query) {
            if let data = try? await fetchFromSwissFoodComposition(query: candidateQuery) {
                return data
            }

            if let data = try? await fetchFromOpenFoodFacts(query: candidateQuery, countries: ["switzerland"]) {
                return data
            }

            if let data = try? await fetchFromOpenFoodFacts(query: candidateQuery, countries: ["germany"]) {
                return data
            }

            if let data = try? await fetchFromOpenFoodFacts(query: candidateQuery, countries: europeanCountries) {
                return data
            }

            if let data = try? await fetchFromOpenFoodFacts(query: candidateQuery, countries: nil) {
                return data
            }
        }

        return try await fetchFromUSDA(query: query)
    }

    /// Fetch nutrition for a packaged food barcode from Swiss/German/EU mirrors first.
    func fetchNutrition(barcode: String) async throws -> NutritionData {
        for host in [
            "https://ch.openfoodfacts.org",
            "https://de.openfoodfacts.org",
            "https://fr.openfoodfacts.org",
            "https://it.openfoodfacts.org",
            "https://world.openfoodfacts.org"
        ] {
            if let data = try? await fetchFromOpenFoodFacts(barcode: barcode, baseURL: host) {
                return data
            }
        }

        throw NutritionError.noResults
    }

    // MARK: - Open Food Facts

    private func fetchFromOpenFoodFacts(query: String, countries: [String]?) async throws -> NutritionData {
        var components = URLComponents(string: "https://world.openfoodfacts.org/cgi/search.pl")!
        var queryItems = [
            URLQueryItem(name: "search_terms", value: query),
            URLQueryItem(name: "json", value: "true"),
            URLQueryItem(name: "page_size", value: "5"),
            URLQueryItem(name: "fields", value: "product_name,nutriments,nutrition_grades"),
        ]
        if let countries, !countries.isEmpty {
            queryItems.append(URLQueryItem(name: "tagtype_0", value: "countries"))
            queryItems.append(URLQueryItem(name: "tag_contains_0", value: "contains"))
            queryItems.append(URLQueryItem(name: "tag_0", value: countries.joined(separator: ",")))
        }
        components.queryItems = queryItems
        guard let url = components.url else { throw NutritionError.invalidURL }

        var request = URLRequest(url: url)
        request.setValue(openFoodFactsUserAgent, forHTTPHeaderField: "User-Agent")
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

    private func fetchFromOpenFoodFacts(barcode: String, baseURL: String) async throws -> NutritionData {
        var components = URLComponents(string: "\(baseURL)/api/v2/product/\(barcode).json")!
        components.queryItems = [
            URLQueryItem(name: "fields", value: "product_name,nutriments,nutrition_grades"),
        ]
        guard let url = components.url else { throw NutritionError.invalidURL }

        var request = URLRequest(url: url)
        request.setValue(openFoodFactsUserAgent, forHTTPHeaderField: "User-Agent")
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

    // MARK: - Swiss Food Composition API

    private func fetchFromSwissFoodComposition(query: String) async throws -> NutritionData {
        for language in ["en", "de"] {
            if let data = try? await fetchFromSwissFoodComposition(query: query, language: language) {
                return data
            }
        }

        throw NutritionError.noResults
    }

    private func fetchFromSwissFoodComposition(query: String, language: String) async throws -> NutritionData {
        var components = URLComponents(string: "\(swissAPIBaseURL)/foods")!
        components.queryItems = [
            URLQueryItem(name: "type", value: "true"),
            URLQueryItem(name: "search", value: query),
            URLQueryItem(name: "lang", value: language),
            URLQueryItem(name: "limit", value: "8")
        ]
        guard let url = components.url else { throw NutritionError.invalidURL }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw NutritionError.serverError
        }

        let foods = try JSONDecoder().decode([SwissFoodSearchResult].self, from: data)
        let rankedFoods = foods
            .map { (food: $0, score: swissMatchScore(for: query, candidate: $0.foodName)) }
            .filter { $0.score > 0 }
            .sorted {
                if $0.score == $1.score {
                    return $0.food.foodName.count < $1.food.foodName.count
                }
                return $0.score > $1.score
            }
            .prefix(3)
            .map(\.food)

        for food in rankedFoods {
            if let nutrition = try? await fetchSwissFoodValues(for: food) {
                return nutrition
            }
        }

        throw NutritionError.noResults
    }

    private func fetchSwissFoodValues(for food: SwissFoodSearchResult) async throws -> NutritionData {
        var components = URLComponents(string: "\(swissAPIBaseURL)/values")!
        components.queryItems = [
            URLQueryItem(name: "DBID", value: String(food.id)),
            URLQueryItem(name: "componentsetid", value: "1"),
            URLQueryItem(name: "lang", value: "en")
        ]
        guard let url = components.url else { throw NutritionError.invalidURL }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw NutritionError.serverError
        }

        let values = try JSONDecoder().decode([SwissFoodValue].self, from: data)
        let nutrients = Dictionary(uniqueKeysWithValues: values.map { ($0.component.code, parseSwissValue($0.value)) })
        guard let kcal = swissNutrient("ENERCC", in: nutrients) else {
            throw NutritionError.noResults
        }

        return NutritionData(
            foodName: food.foodName,
            source: .swissFoodComposition,
            nutriScore: nil,
            kcalPer100g: kcal,
            proteinPer100g: swissNutrient("PROT625", in: nutrients) ?? 0,
            carbsPer100g: swissNutrient("CHO", in: nutrients) ?? 0,
            sugarPer100g: swissNutrient("SUGAR", in: nutrients) ?? 0,
            fatPer100g: swissNutrient("FAT", in: nutrients) ?? 0,
            saturatedFatPer100g: swissNutrient("FASAT", in: nutrients) ?? 0,
            fiberPer100g: swissNutrient("FIBT", in: nutrients) ?? 0,
            sodiumPer100g: swissNutrient("NA", in: nutrients),
            potassiumPer100g: swissNutrient("K", in: nutrients),
            calciumPer100g: swissNutrient("CA", in: nutrients),
            ironPer100g: swissNutrient("FE", in: nutrients),
            vitaminAPer100g: swissNutrient("VITARAE", in: nutrients) ?? swissNutrient("VITARE", in: nutrients),
            vitaminCPer100g: swissNutrient("VITC", in: nutrients),
            vitaminDPer100g: swissNutrient("VITD", in: nutrients)
        )
    }

    private func swissNutrient(_ code: String, in nutrients: [String: Double?]) -> Double? {
        nutrients[code] ?? nil
    }

    private func parseSwissValue(_ rawValue: String) -> Double? {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.lowercased() != "n.d.", trimmed.lowercased() != "tr." else {
            return nil
        }

        let cleaned = trimmed
            .replacingOccurrences(of: "<", with: "")
            .replacingOccurrences(of: ">", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return Double(cleaned)
    }

    private func swissMatchScore(for query: String, candidate: String) -> Int {
        let normalizedQuery = normalizedSearchText(query)
        let normalizedCandidate = normalizedSearchText(candidate)

        if normalizedCandidate == normalizedQuery { return 500 }
        if normalizedCandidate.hasPrefix(normalizedQuery) { return 400 }
        if normalizedCandidate.contains(normalizedQuery) { return 300 }

        let queryTokens = Set(normalizedQuery.split(separator: " ").map(String.init))
        let candidateTokens = Set(normalizedCandidate.split(separator: " ").map(String.init))
        let overlap = queryTokens.intersection(candidateTokens).count
        if overlap > 0 { return overlap * 100 }

        return 0
    }

    private func prioritizedQueries(for query: String) -> [String] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        var orderedQueries = [trimmed]
        orderedQueries.append(contentsOf: regionalAliases(for: trimmed))

        var seen: Set<String> = []
        return orderedQueries.filter { candidate in
            let normalized = candidate.lowercased()
            guard !normalized.isEmpty, !seen.contains(normalized) else { return false }
            seen.insert(normalized)
            return true
        }
    }

    private func regionalAliases(for query: String) -> [String] {
        let normalized = query.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

        let aliases: [String: [String]] = [
            "fries": ["pommes frites", "frites"],
            "french fries": ["pommes frites", "frites"],
            "potato chips": ["chips", "kartoffelchips"],
            "chips": ["kartoffelchips"],
            "oatmeal": ["haferbrei", "porridge"],
            "ground beef": ["rinderhackfleisch", "hackfleisch"],
            "mashed potatoes": ["kartoffelpuree", "kartoffelstock"],
            "bread roll": ["brotchen", "broetchen"],
            "cottage cheese": ["huettenkaese", "frischkaese"],
            "granola": ["muesli"],
            "zucchini": ["courgette"],
            "eggplant": ["aubergine"],
            "arugula": ["rucola"],
            "bell pepper": ["peperoni", "paprika"],
            "beets": ["rote bete", "randen"],
            "cookie": ["keks", "guetzli"],
            "donut": ["berliner"],
            "pancakes": ["pfannkuchen", "crepes"],
            "waffles": ["waffeln"],
            "yogurt": ["joghurt", "yoghurt"],
            "candy": ["suessigkeiten", "sussigkeiten"]
        ]

        return aliases[normalized] ?? []
    }

    private func normalizedSearchText(_ text: String) -> String {
        let folded = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        let separated = folded.unicodeScalars.map { scalar -> Character in
            CharacterSet.alphanumerics.contains(scalar) ? Character(scalar) : " "
        }
        return String(separated)
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .lowercased()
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
