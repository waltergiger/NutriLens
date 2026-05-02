import Foundation

struct NutritionData: Codable, Equatable {
    // Per 100 g baseline — all UI values are derived by scaling to portionGrams
    let foodName: String
    let source: NutritionSource
    let nutriScore: String?   // "A"–"E"

    // Macros (g per 100 g)
    let kcalPer100g: Double
    let proteinPer100g: Double
    let carbsPer100g: Double
    let sugarPer100g: Double
    let fatPer100g: Double
    let saturatedFatPer100g: Double
    let fiberPer100g: Double

    // Micros (mg or µg per 100 g; nil when unavailable)
    let sodiumPer100g: Double?
    let potassiumPer100g: Double?
    let calciumPer100g: Double?
    let ironPer100g: Double?
    let vitaminAPer100g: Double?   // µg RAE
    let vitaminCPer100g: Double?   // mg
    let vitaminDPer100g: Double?   // µg

    // Derived helpers scaled to a given portion
    func kcal(for grams: Double) -> Double { kcalPer100g * grams / 100 }
    func protein(for grams: Double) -> Double { proteinPer100g * grams / 100 }
    func carbs(for grams: Double) -> Double { carbsPer100g * grams / 100 }
    func sugar(for grams: Double) -> Double { sugarPer100g * grams / 100 }
    func fat(for grams: Double) -> Double { fatPer100g * grams / 100 }
    func saturatedFat(for grams: Double) -> Double { saturatedFatPer100g * grams / 100 }
    func fiber(for grams: Double) -> Double { fiberPer100g * grams / 100 }
    func sodium(for grams: Double) -> Double? { sodiumPer100g.map { $0 * grams / 100 } }
    func potassium(for grams: Double) -> Double? { potassiumPer100g.map { $0 * grams / 100 } }
    func calcium(for grams: Double) -> Double? { calciumPer100g.map { $0 * grams / 100 } }
    func iron(for grams: Double) -> Double? { ironPer100g.map { $0 * grams / 100 } }
    func vitaminA(for grams: Double) -> Double? { vitaminAPer100g.map { $0 * grams / 100 } }
    func vitaminC(for grams: Double) -> Double? { vitaminCPer100g.map { $0 * grams / 100 } }
    func vitaminD(for grams: Double) -> Double? { vitaminDPer100g.map { $0 * grams / 100 } }
}

enum NutritionSource: String, Codable {
    case swissFoodComposition = "Swiss Food Composition"
    case openFoodFacts = "OpenFoodFacts"
    case usda = "USDA"
    case mock = "Mock"
    case manual = "Manual"
}

// MARK: - Mock data for simulator previews

extension NutritionData {
    static let mockApple = NutritionData(
        foodName: "Apple",
        source: .mock,
        nutriScore: "A",
        kcalPer100g: 52,
        proteinPer100g: 0.3,
        carbsPer100g: 14,
        sugarPer100g: 10,
        fatPer100g: 0.2,
        saturatedFatPer100g: 0.0,
        fiberPer100g: 2.4,
        sodiumPer100g: 1,
        potassiumPer100g: 107,
        calciumPer100g: 6,
        ironPer100g: 0.1,
        vitaminAPer100g: 3,
        vitaminCPer100g: 4.6,
        vitaminDPer100g: 0
    )

    static let mockPasta = NutritionData(
        foodName: "Pasta (cooked)",
        source: .mock,
        nutriScore: "B",
        kcalPer100g: 131,
        proteinPer100g: 5.0,
        carbsPer100g: 25,
        sugarPer100g: 0.6,
        fatPer100g: 1.1,
        saturatedFatPer100g: 0.2,
        fiberPer100g: 1.8,
        sodiumPer100g: 1,
        potassiumPer100g: 44,
        calciumPer100g: 7,
        ironPer100g: 0.5,
        vitaminAPer100g: nil,
        vitaminCPer100g: nil,
        vitaminDPer100g: nil
    )

    static let mockChicken = NutritionData(
        foodName: "Grilled Chicken Breast",
        source: .mock,
        nutriScore: nil,
        kcalPer100g: 165,
        proteinPer100g: 31,
        carbsPer100g: 0,
        sugarPer100g: 0,
        fatPer100g: 3.6,
        saturatedFatPer100g: 1.0,
        fiberPer100g: 0,
        sodiumPer100g: 74,
        potassiumPer100g: 256,
        calciumPer100g: 11,
        ironPer100g: 0.7,
        vitaminAPer100g: nil,
        vitaminCPer100g: nil,
        vitaminDPer100g: nil
    )
}
