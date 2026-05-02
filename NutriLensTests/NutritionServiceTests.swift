import XCTest
@testable import NutriLens

final class NutritionServiceTests: XCTestCase {

    // MARK: - NutritionData scaling

    func test_kcalScalesWithPortion() {
        let n = NutritionData.mockApple
        XCTAssertEqual(n.kcal(for: 100), n.kcalPer100g, accuracy: 0.001)
        XCTAssertEqual(n.kcal(for: 200), n.kcalPer100g * 2, accuracy: 0.001)
        XCTAssertEqual(n.kcal(for: 50), n.kcalPer100g * 0.5, accuracy: 0.001)
    }

    func test_macrosScaleWithPortion() {
        let n = NutritionData.mockChicken
        let portion = 180.0
        XCTAssertEqual(n.protein(for: portion), n.proteinPer100g * portion / 100, accuracy: 0.001)
        XCTAssertEqual(n.fat(for: portion), n.fatPer100g * portion / 100, accuracy: 0.001)
        XCTAssertEqual(n.carbs(for: portion), n.carbsPer100g * portion / 100, accuracy: 0.001)
    }

    func test_micros_nil_when_not_available() {
        let n = NutritionData.mockPasta
        XCTAssertNil(n.vitaminA(for: 100))
        XCTAssertNil(n.vitaminC(for: 100))
        XCTAssertNil(n.vitaminD(for: 100))
    }

    func test_micros_scale_when_available() {
        let n = NutritionData.mockApple
        let portion = 150.0
        XCTAssertEqual(n.vitaminC(for: portion)!, n.vitaminCPer100g! * portion / 100, accuracy: 0.001)
        XCTAssertEqual(n.sodium(for: portion)!, n.sodiumPer100g! * portion / 100, accuracy: 0.001)
    }

    func test_nutriScore_preserved() {
        XCTAssertEqual(NutritionData.mockApple.nutriScore, "A")
        XCTAssertEqual(NutritionData.mockPasta.nutriScore, "B")
        XCTAssertNil(NutritionData.mockChicken.nutriScore)
    }

    // MARK: - NutritionSource

    func test_source_rawValues() {
        XCTAssertEqual(NutritionSource.swissFoodComposition.rawValue, "Swiss Food Composition")
        XCTAssertEqual(NutritionSource.openFoodFacts.rawValue, "OpenFoodFacts")
        XCTAssertEqual(NutritionSource.usda.rawValue, "USDA")
        XCTAssertEqual(NutritionSource.mock.rawValue, "Mock")
    }
}
