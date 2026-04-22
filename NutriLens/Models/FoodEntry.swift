import Foundation
import SwiftData

@Model
final class FoodEntry {
    var id: UUID
    var date: Date                 // calendar day (time stripped to midnight)
    var meal: String               // Meal.rawValue — stored as String for SwiftData compatibility
    var foodName: String
    var thumbnailData: Data?
    var portionGrams: Double
    var kcal: Double
    var protein: Double
    var carbs: Double
    var sugar: Double
    var fat: Double
    var saturatedFat: Double
    var fiber: Double
    var sodium: Double
    var nutriScore: String?
    var source: String             // NutritionSource.rawValue
    var loggedAt: Date

    init(
        id: UUID = UUID(),
        date: Date = Calendar.current.startOfDay(for: Date()),
        meal: Meal,
        foodName: String,
        thumbnailData: Data? = nil,
        portionGrams: Double,
        kcal: Double,
        protein: Double,
        carbs: Double,
        sugar: Double,
        fat: Double,
        saturatedFat: Double,
        fiber: Double,
        sodium: Double,
        nutriScore: String? = nil,
        source: NutritionSource,
        loggedAt: Date = Date()
    ) {
        self.id = id
        self.date = date
        self.meal = meal.rawValue
        self.foodName = foodName
        self.thumbnailData = thumbnailData
        self.portionGrams = portionGrams
        self.kcal = kcal
        self.protein = protein
        self.carbs = carbs
        self.sugar = sugar
        self.fat = fat
        self.saturatedFat = saturatedFat
        self.fiber = fiber
        self.sodium = sodium
        self.nutriScore = nutriScore
        self.source = source.rawValue
        self.loggedAt = loggedAt
    }

    var mealType: Meal {
        Meal(rawValue: meal) ?? .snack
    }
}

// MARK: - Mock entries for simulator previews
extension FoodEntry {
    static func mockEntries(for date: Date = Date()) -> [FoodEntry] {
        let day = Calendar.current.startOfDay(for: date)
        return [
            FoodEntry(date: day, meal: .breakfast, foodName: "Oatmeal", portionGrams: 200,
                      kcal: 140, protein: 5, carbs: 27, sugar: 1, fat: 2.5,
                      saturatedFat: 0.5, fiber: 4, sodium: 5, source: .mock),
            FoodEntry(date: day, meal: .breakfast, foodName: "Banana", portionGrams: 120,
                      kcal: 107, protein: 1.3, carbs: 27, sugar: 14, fat: 0.4,
                      saturatedFat: 0.1, fiber: 3.1, sodium: 1, nutriScore: "A", source: .mock),
            FoodEntry(date: day, meal: .lunch, foodName: "Grilled Chicken Breast", portionGrams: 180,
                      kcal: 297, protein: 55.8, carbs: 0, sugar: 0, fat: 6.5,
                      saturatedFat: 1.8, fiber: 0, sodium: 133, nutriScore: "A", source: .mock),
            FoodEntry(date: day, meal: .lunch, foodName: "Brown Rice", portionGrams: 150,
                      kcal: 166, protein: 3.5, carbs: 35, sugar: 0.5, fat: 1.3,
                      saturatedFat: 0.3, fiber: 1.8, sodium: 5, nutriScore: "B", source: .mock),
            FoodEntry(date: day, meal: .snack, foodName: "Apple", portionGrams: 150,
                      kcal: 78, protein: 0.4, carbs: 21, sugar: 15, fat: 0.3,
                      saturatedFat: 0.05, fiber: 3.6, sodium: 1.5, nutriScore: "A", source: .mock),
            FoodEntry(date: day, meal: .dinner, foodName: "Pasta with Tomato Sauce", portionGrams: 300,
                      kcal: 393, protein: 12, carbs: 72, sugar: 8, fat: 5,
                      saturatedFat: 1, fiber: 5, sodium: 400, nutriScore: "B", source: .mock),
        ]
    }
}
