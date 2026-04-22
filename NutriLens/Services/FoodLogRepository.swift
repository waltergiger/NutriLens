import Foundation
import SwiftData

// MARK: - FoodLogRepository
// SwiftData CRUD abstraction for FoodEntry. All mutations must be called on the main actor
// since ModelContext is not Sendable.

@MainActor
final class FoodLogRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    // MARK: - Create

    func insert(_ entry: FoodEntry) throws {
        context.insert(entry)
        try context.save()
    }

    // MARK: - Read

    func entries(for date: Date) throws -> [FoodEntry] {
        let start = Calendar.current.startOfDay(for: date)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start)!
        let predicate = #Predicate<FoodEntry> { entry in
            entry.date >= start && entry.date < end
        }
        let descriptor = FetchDescriptor<FoodEntry>(
            predicate: predicate,
            sortBy: [SortDescriptor(\.loggedAt)]
        )
        return try context.fetch(descriptor)
    }

    func allEntries() throws -> [FoodEntry] {
        let descriptor = FetchDescriptor<FoodEntry>(sortBy: [SortDescriptor(\.loggedAt, order: .reverse)])
        return try context.fetch(descriptor)
    }

    /// Returns distinct calendar days that have at least one logged entry.
    func daysWithEntries() throws -> Set<Date> {
        let all = try allEntries()
        return Set(all.map { Calendar.current.startOfDay(for: $0.date) })
    }

    // MARK: - Update

    func update(_ entry: FoodEntry, portionGrams: Double, nutrition: NutritionData) throws {
        entry.portionGrams = portionGrams
        entry.kcal = nutrition.kcal(for: portionGrams)
        entry.protein = nutrition.protein(for: portionGrams)
        entry.carbs = nutrition.carbs(for: portionGrams)
        entry.sugar = nutrition.sugar(for: portionGrams)
        entry.fat = nutrition.fat(for: portionGrams)
        entry.saturatedFat = nutrition.saturatedFat(for: portionGrams)
        entry.fiber = nutrition.fiber(for: portionGrams)
        entry.sodium = nutrition.sodium(for: portionGrams) ?? entry.sodium
        try context.save()
    }

    // MARK: - Delete

    func delete(_ entry: FoodEntry) throws {
        context.delete(entry)
        try context.save()
    }

    func deleteAll(in dateRange: ClosedRange<Date>) throws {
        let start = dateRange.lowerBound
        let end = dateRange.upperBound
        let predicate = #Predicate<FoodEntry> { entry in
            entry.date >= start && entry.date <= end
        }
        try context.delete(model: FoodEntry.self, where: predicate)
        try context.save()
    }

    // MARK: - Aggregation

    struct DailyTotals {
        let kcal: Double
        let protein: Double
        let carbs: Double
        let fat: Double

        static let zero = DailyTotals(kcal: 0, protein: 0, carbs: 0, fat: 0)
    }

    func dailyTotals(for date: Date) throws -> DailyTotals {
        let items = try entries(for: date)
        return DailyTotals(
            kcal: items.reduce(0) { $0 + $1.kcal },
            protein: items.reduce(0) { $0 + $1.protein },
            carbs: items.reduce(0) { $0 + $1.carbs },
            fat: items.reduce(0) { $0 + $1.fat }
        )
    }

    // MARK: - CSV Export

    func exportCSV(for dateRange: ClosedRange<Date>? = nil) throws -> String {
        let items: [FoodEntry]
        if let range = dateRange {
            items = try allEntries().filter { range.contains($0.date) }
        } else {
            items = try allEntries()
        }

        let header = "Date,Meal,Food,Portion(g),kcal,Protein(g),Carbs(g),Sugar(g),Fat(g),SatFat(g),Fiber(g),Sodium(mg),NutriScore,Source"
        let df = ISO8601DateFormatter()
        let rows = items.map { e in
            "\(df.string(from: e.date)),\(e.meal),\"\(e.foodName)\",\(e.portionGrams),\(e.kcal),\(e.protein),\(e.carbs),\(e.sugar),\(e.fat),\(e.saturatedFat),\(e.fiber),\(e.sodium),\(e.nutriScore ?? ""),\(e.source)"
        }
        return ([header] + rows).joined(separator: "\n")
    }
}
